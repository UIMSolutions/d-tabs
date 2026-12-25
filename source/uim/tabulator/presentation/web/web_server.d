/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.presentation.web.web_server;

import core.sync.semaphore : Semaphore;
import core.time : days, Duration;
import std.algorithm : findSplitAfter;
import std.array : appender;
import std.ascii : isAlphaNum;
import std.conv : ConvException, to;
import std.digest : toHexString;
import std.digest.crc : crc32Of;
import std.file : readFile = read, removeFile = remove;
import std.format : format;
import std.string : representation;
import vibe.core.core : runEventLoop;
import vibe.core.log : logError;
import vibe.http.router;
import vibe.http.server;
import vibe.inet.webform : FormFields;
import vibe.stream.tls : createTLSContext, TLSContextKind;
import uim.tabulator.application.dtos.exported_file;
import uim.tabulator.domain.enumerations.language;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.infrastructure.configuration.app_config;
import uim.tabulator.ports.repositories.language_repository;
import uim.tabulator.ports.services.translator;
import uim.tabulator.ports.storages.export_storage;
import uim.tabulator.ports.usecases.tab_editor;
import uim.tabulator.presentation.web.page_view;

private struct Asset { string name, contentType, content; }

/// All static files are embedded: no CDN, the application works offline.
private immutable Asset[] assets = [
    Asset("tabler.min.css", "text/css; charset=utf-8", import("assets/tabler.min.css")),
    Asset("app.css", "text/css; charset=utf-8", import("assets/app.css")),
    Asset("htmx.min.js", "text/javascript; charset=utf-8", import("assets/htmx.min.js")),
    Asset("app.js", "text/javascript; charset=utf-8", import("assets/app.js")),
];

/// Driving adapter: vibe.d web server with Diet pages and htmx fragments.
/// All requests run in one event loop; use cases do not yield, so edits never overlap.
final class WebServer
{
    private alias Handler = void delegate(HTTPServerRequest, HTTPServerResponse);
    private enum cookieName = "tabulator_lang";
    private enum maxUpload = 4 * 1024 * 1024;

    private TabEditorPort editor;
    private TranslatorPort translator;
    private AppConfig config;
    private ExportStorage exports;              // desktop only, otherwise null
    private LanguageRepository languages;       // desktop only, otherwise null
    private string assetVersion;
    private ushort port;
    private Semaphore started;
    private string startError;

    /// With `exports` and `languages` the server works for a single desktop user.
    this(TabEditorPort editor, TranslatorPort translator, AppConfig config,
         ExportStorage exports = null, LanguageRepository languages = null)
    {
        this.editor = editor;
        this.translator = translator;
        this.config = config;
        this.exports = exports;
        this.languages = languages;
        started = new Semaphore;
        string all;
        foreach (a; assets) all ~= a.content;
        assetVersion = crc32Of(all).toHexString.idup;
    }

    /// Valid once the server has started (port 0 = any free port).
    string url() const { return scheme ~ config.bindAddress ~ ":" ~ port.to!string ~ "/"; }

    /// Starts the server and blocks in the event loop of the calling thread.
    /// onStarted runs as soon as the port is really in use.
    void run(scope void delegate() onStarted = null)
    {
        HTTPListener listener;
        try
        {
            listener = listen();
            port = listener.bindAddresses[0].port;
        }
        catch (Exception e)
        {
            startError = e.msg;
            started.notify();
            throw e;
        }
        scope (exit) listener.stopListening();
        started.notify();
        if (onStarted) onStarted();
        runEventLoop();
    }

    /// Waits for run() in another thread to start; returns the error message or null.
    string waitUntilStarted(Duration timeout)
    {
        return started.wait(timeout) ? startError : "timeout";
    }

    private string scheme() const @safe { return config.tls ? "https://" : "http://"; }

    private HTTPListener listen()
    {
        auto router = new URLRouter;
        router.any("*", &guard);
        router.get("/", page(&index));
        router.get("/help", page(&help));
        router.get("/about", page(&about));
        router.post("/tabs", page(&create));
        router.post("/import", page(&importTab));
        router.get("/tabs/:id", page(&edit));
        router.post("/tabs/:id/delete", page((req, res) { editor.remove(req.params["id"]); res.redirect("/", 303); }));
        router.get("/tabs/:id/export/:format", page(&download));
        router.post("/tabs/:id/export/:format", page(&exportToFolder));

        router.post("/tabs/:id/title", change((id, form) => editor.rename(id, form.get("title", ""))));
        router.post("/tabs/:id/notes", change((id, form) => editor.addNote(id,
            number!size_t(form.get("string", ""), "error.string"), number!int(form.get("fret", ""), "error.fret"),
            technique(form.get("technique", "")))));
        router.post("/tabs/:id/chords", change((id, form) => editor.addChord(id, form.get("chord", ""))));
        router.post("/tabs/:id/rests", change((id, form) => editor.addRest(id)));
        router.post("/tabs/:id/bars", change((id, form) => editor.addBar(id)));
        router.post("/tabs/:id/undo", change((id, form) => editor.undo(id)));
        router.post("/tabs/:id/clear", change((id, form) => editor.clear(id)));
        foreach (a; assets) router.get("/assets/" ~ a.name, serve(a));

        auto settings = new HTTPServerSettings;
        settings.port = config.port;
        settings.bindAddresses = [config.bindAddress];
        settings.maxRequestSize = maxUpload;
        settings.errorPageHandler = (HTTPServerRequest req, HTTPServerResponse res, HTTPServerErrorInfo error) @trusted {
            if (error.code >= 500) logError("%s", error.debugMessage);
            failure(req, res, error.code == HTTPStatus.notFound ? "error.pageNotFound"
                : error.code == HTTPStatus.requestEntityTooLarge ? "error.fileSize" : "error.internal");
        };
        if (config.tls)
        {
            settings.tlsContext = createTLSContext(TLSContextKind.server);
            settings.tlsContext.useCertificateChainFile(config.tlsCertificate);
            settings.tlsContext.usePrivateKeyFile(config.tlsKey);
        }
        return listenHTTP(settings, router);
    }

    // ------------------------------------------------------------ protection

    /// Foreign web pages must not be able to use the server (CSRF), and on a loopback address only
    /// requests to that address are accepted (DNS rebinding).
    private void guard(HTTPServerRequest req, HTTPServerResponse res) @safe
    {
        immutable host = req.headers.get("Host", "");
        immutable origin = req.headers.get("Origin", "");
        immutable suffix = ":" ~ port.to!string;
        immutable ownHost = !config.loopback || host == "127.0.0.1" ~ suffix || host == "localhost" ~ suffix;
        if (!ownHost || (origin.length && origin.findSplitAfter("://")[1] != host))
        {
            res.statusCode = HTTPStatus.forbidden;
            res.writeBody("forbidden", "text/plain");
            return;
        }
        res.headers["Content-Security-Policy"] =
            "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; font-src 'self'; "
            ~ "connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'";
        res.headers["X-Content-Type-Options"] = "nosniff";
        res.headers["Referrer-Policy"] = "same-origin"; // "no-referrer" would turn the Origin of forms into "null"
    }

    // ------------------------------------------------------------ handler wrappers

    private static HTTPServerRequestDelegateS serve(immutable Asset asset)
    {
        return (scope HTTPServerRequest req, scope HTTPServerResponse res) @safe {
            res.headers["Cache-Control"] = "public, max-age=31536000, immutable"; // the URL contains the version
            res.writeBody(asset.content, asset.contentType);
        };
    }

    /// Violated rules become a translated error page.
    private HTTPServerRequestDelegate page(Handler handler)
    {
        return (HTTPServerRequest req, HTTPServerResponse res) @trusted {
            try handler(req, res);
            catch (TabNotFoundException e)
            {
                res.statusCode = HTTPStatus.notFound;
                failure(req, res, e.key);
            }
            catch (DomainException e)
            {
                res.statusCode = HTTPStatus.unprocessableEntity;
                failure(req, res, e.key, e.args);
            }
        };
    }

    /// Changes a tab; answers with the new sheet (htmx) or the whole editor.
    private HTTPServerRequestDelegate change(void delegate(string id, ref FormFields form) action)
    {
        return page((req, res) {
            immutable id = req.params["id"];
            auto view = pageView(req, res);
            try
            {
                action(id, req.form);
                if (!isFragment(req)) { res.redirect("/tabs/" ~ id, 303); return; }
            }
            catch (TabNotFoundException e) throw e;
            catch (DomainException e)
            {
                res.statusCode = HTTPStatus.unprocessableEntity;
                view.error = view.message(e);
            }
            showEditor(req, res, view, id);
        });
    }

    // ------------------------------------------------------------ pages

    private void index(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto view = pageView(req, res);
        view.library = editor.list();
        res.render!("index.dt", view);
    }

    private void edit(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto view = pageView(req, res);
        showEditor(req, res, view, req.params["id"]);
    }

    private void showEditor(HTTPServerRequest req, HTTPServerResponse res, PageView view, string id)
    {
        view.id = id;
        view.tab = editor.open(id);
        view.path = "/tabs/" ~ id;
        if (isFragment(req)) res.render!("_sheet.dt", view);
        else res.render!("editor.dt", view);
    }

    private void help(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto view = pageView(req, res);
        view.path = "/help";
        if (isFragment(req)) res.render!("_help.dt", view);
        else res.render!("help.dt", view);
    }

    private void about(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto view = pageView(req, res);
        view.path = "/about";
        if (isFragment(req)) res.render!("_about.dt", view);
        else res.render!("about.dt", view);
    }

    private void create(HTTPServerRequest req, HTTPServerResponse res)
    {
        res.redirect("/tabs/" ~ editor.create(req.form.get("title", ""), req.form.get("tuning", "")), 303);
    }

    private void importTab(HTTPServerRequest req, HTTPServerResponse res)
    {
        scope (exit) foreach (f; req.files.byValue) removeFile(f.tempPath.toString);
        auto file = "file" in req.files;
        if (!file || !file.filename.name.length) throw new DomainException("error.noFile");
        immutable id = editor.importFile(file.filename.name, cast(ubyte[]) readFile(file.tempPath.toString));
        res.redirect("/tabs/" ~ id, 303);
    }

    private void download(HTTPServerRequest req, HTTPServerResponse res)
    {
        auto file = editor.exportFile(req.params["id"], req.params["format"]);
        res.headers["Cache-Control"] = "no-store";
        res.headers["Content-Disposition"] =
            `attachment; filename="tab"; filename*=UTF-8''` ~ percentEncoded(file.name);
        res.writeBody(file.content, "application/octet-stream");
    }

    private void exportToFolder(HTTPServerRequest req, HTTPServerResponse res)
    {
        if (exports is null) throw new DomainException("error.pageNotFound");
        immutable id = req.params["id"];
        auto view = pageView(req, res);
        try view.notice = view.t("editor.exported", exports.store(editor.exportFile(id, req.params["format"])));
        catch (TabNotFoundException e) throw e;
        catch (DomainException e)
        {
            res.statusCode = HTTPStatus.unprocessableEntity;
            view.error = view.message(e);
        }
        showEditor(req, res, view, id);
    }

    private void failure(HTTPServerRequest req, HTTPServerResponse res, string key, string[] args = null)
    {
        auto view = pageView(req, res);
        view.error = view.t(key, args);
        if (isFragment(req)) res.render!("_messages.dt", view);
        else res.render!("error.dt", view);
    }

    // ------------------------------------------------------------ helpers

    /// htmx only loads the changed part, a direct request the whole page.
    private static bool isFragment(HTTPServerRequest req) @safe
    {
        return req.headers.get("HX-Request", "") == "true";
    }

    /// Precedence: ?lang= (remembered), saved choice, configuration, Accept-Language, English.
    private PageView pageView(HTTPServerRequest req, HTTPServerResponse res)
    {
        res.headers["Cache-Control"] = "no-store";
        Language language;
        if (tryParseLanguage(req.query.get("lang", ""), language)) remember(language, res);
        else if (!tryParseLanguage(req.cookies.get(cookieName, ""), language)
              && !(languages !is null && languages.load(language))
              && !tryParseLanguage(config.language, language))
            language = translator.negotiate(req.headers.get("Accept-Language", ""), Language.english);

        auto view = PageView(language, assetVersion, translator);
        view.desktop = exports !is null;
        view.formats = editor.formats;
        return view;
    }

    private void remember(Language language, HTTPServerResponse res)
    {
        if (languages !is null) { languages.save(language); return; }
        auto cookie = new Cookie;
        cookie.value = language;
        cookie.path = "/";
        cookie.maxAge = 365.days;
        cookie.httpOnly = true;
        cookie.secure = config.tls;
        cookie.sameSite = Cookie.SameSite.strict;
        res.cookies[cookieName] = cookie;
    }

    private static T number(T)(string text, string errorKey)
    {
        import std.string : strip;
        try return text.strip.to!T;
        catch (ConvException) throw new DomainException(errorKey, [text]);
    }

    private static Technique technique(string text)
    {
        try return text.to!Technique;
        catch (ConvException) throw new DomainException("error.technique");
    }

    private static string percentEncoded(string name)
    {
        auto o = appender!string;
        foreach (b; name.representation)
            if (b < 0x80 && (isAlphaNum(cast(char) b) || b == '.' || b == '-' || b == '_')) o.put(cast(char) b);
            else o.put(format("%%%02X", b));
        return o.data;
    }
}
