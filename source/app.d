/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module app;

import std.stdio : stderr, stdout, writeln;
import uim.tabulator.application.dtos.app_info;
import uim.tabulator.application.services.translation_service;
import uim.tabulator.application.usecases.edit_tabs;
import uim.tabulator.domain.enumerations.language;
import uim.tabulator.infrastructure.configuration.app_config;
import uim.tabulator.persistence.mappers.gp4_format;
import uim.tabulator.persistence.mappers.json_format;
import uim.tabulator.persistence.mappers.text_format;
import uim.tabulator.persistence.repositories.embedded_translation_repository;
import uim.tabulator.persistence.repositories.file_language_repository;
import uim.tabulator.persistence.repositories.file_tab_repository;
import uim.tabulator.persistence.repositories.file_translation_repository;
import uim.tabulator.persistence.repositories.memory_tab_repository;
import uim.tabulator.persistence.storages.folder_export_storage;
import uim.tabulator.ports.repositories.tab_repository;
import uim.tabulator.ports.services.translator;
import uim.tabulator.ports.usecases.tab_editor;
import uim.tabulator.presentation.cli.options;
import uim.tabulator.presentation.web.web_server;
import uim.tabulator.presentation.webview.webview_window;

/// Composition root: the only place that knows the concrete adapters.
int main(string[] args)
{
    try return run(args);
    catch (Exception e)
    {
        stderr.writeln("d-tabs: ", e.msg);
        return 1;
    }
}

private int run(string[] args)
{
    auto config = AppConfig.load();
    immutable options = parseCommandLine(args, config);
    auto translator = new TranslationService(new EmbeddedTranslationRepository,
                                             new FileTranslationRepository(config.translationsDir));
    immutable language = consoleLanguage(config.language);

    if (options.help)        { writeln(helpText(translator, language)); return 0; }
    if (options.showVersion) { writeln(versionText(translator, language)); return 0; }

    if (config.mode == "desktop" && !desktopAvailable)
    {
        stderr.writeln("d-tabs: ", translator.text(language, "cli.noDesktop"));
        return 1;
    }

    TabRepository tabs;
    if (config.storage == "memory") tabs = new MemoryTabRepository;
    else tabs = new FileTabRepository(config.libraryDir);
    auto editor = new EditTabs(tabs, new JsonFormat, new TextFormat, new Gp4Format);

    if (config.mode == "server" || !desktopAvailable) return runServer(editor, translator, config, language);
    return runDesktop(editor, translator, config, options.languageGiven, language);
}

private int runServer(TabEditorPort editor, TranslatorPort translator, AppConfig config, Language language)
{
    auto server = new WebServer(editor, translator, config);
    if (!config.loopback) stderr.writeln("d-tabs: ", translator.text(language, "cli.open"));
    server.run({
        writeln(translator.text(language, "cli.running"), " ", server.url);
        stdout.flush();
    });
    return 0;
}

version (Headless)
{
    private enum desktopAvailable = false;
    private int runDesktop(TabEditorPort, TranslatorPort, AppConfig, bool, Language) { assert(0); }
}
else
{
    private enum desktopAvailable = true;

    /// Desktop mode: server on a free local port in a background thread, webview window on the main thread.
    private int runDesktop(TabEditorPort editor, TranslatorPort translator, AppConfig config,
                           bool languageGiven, Language language)
    {
        import core.stdc.signal : SIG_DFL, SIGINT, signal, SIGTERM;
        import core.thread : Thread;
        import core.time : seconds;
        import std.path : buildPath;

        config.bindAddress = "127.0.0.1";
        config.port = 0;
        config.tlsCertificate = config.tlsKey = null; // the window only talks to this process
        auto server = new WebServer(editor, translator, config,
            new FolderExportStorage(config.exportDir.length ? config.exportDir : downloadDir),
            new FileLanguageRepository(config.libraryDir.buildPath("language")));

        auto thread = new Thread({
            try server.run();
            catch (Exception) {} // reported through waitUntilStarted
        });
        thread.isDaemon = true;
        thread.start();

        if (immutable error = server.waitUntilStarted(10.seconds))
        {
            stderr.writeln(translator.text(language, "cli.serverFailed"), " ", error);
            return 1;
        }
        // vibe.d catches SIGINT/SIGTERM but only ends its event loop, not the window.
        signal(SIGINT, SIG_DFL);
        signal(SIGTERM, SIG_DFL);
        showWindow(AppInfo.name, server.url ~ (languageGiven ? "?lang=" ~ language : ""), 1100, 860);
        return 0;
    }

    /// The user's Downloads folder, which has a translated name on many systems.
    private string downloadDir()
    {
        import std.path : expandTilde;
        import std.process : execute;
        import std.string : strip;

        try
        {
            immutable r = execute(["xdg-user-dir", "DOWNLOAD"]);
            if (r.status == 0 && r.output.strip.length) return r.output.strip;
        }
        catch (Exception) {} // xdg-user-dirs not installed
        return "~/Downloads".expandTilde;
    }
}
