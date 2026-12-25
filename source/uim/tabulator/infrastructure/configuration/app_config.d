/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.infrastructure.configuration.app_config;

import std.algorithm : among;
import std.conv : to;
import std.exception : enforce;
import std.file : exists, readText;
import std.json : JSONValue, parseJSON;
import std.path : buildPath, expandTilde;
import std.process : environment;
import std.string : toUpper;

/// Configuration. Precedence: embedded defaults < config/default.json < environment variables
/// (< command line, see presentation.cli).
struct AppConfig
{
    string mode;            /// "desktop", "server" or "auto" (desktop if built in)
    string bindAddress;     /// address the server listens on
    ushort port;            /// used in server mode; the desktop window picks a free port
    string language;        /// "auto" or language code
    string storage;         /// "file" or "memory"
    string dataDir;         /// tab library; empty = d-tabs/library in the user data directory
    string exportDir;       /// exports in desktop mode; empty = Downloads
    string translationsDir;
    string tlsCertificate;  /// PEM files; both set = HTTPS
    string tlsKey;

    bool tls() const pure nothrow @nogc @safe { return tlsCertificate.length && tlsKey.length; }

    /// Only reachable from this computer?
    bool loopback() const pure nothrow @nogc @safe { return bindAddress == "127.0.0.1"; }

    string libraryDir() const
    {
        if (dataDir.length) return dataDir.expandTilde;
        immutable xdg = environment.get("XDG_DATA_HOME", "");
        return (xdg.length ? xdg : "~/.local/share".expandTilde).buildPath("d-tabs", "library");
    }

    static AppConfig load(string file = "config/default.json")
    {
        AppConfig c;
        c.apply(parseJSON(import("default.json")));
        if (file.exists) c.apply(parseJSON(file.readText));
        c.applyEnvironment(environment.toAA);
        return c;
    }

    /// Throws on contradictory values. To be called when all sources have been applied.
    void validate() const
    {
        enforce(mode.among("auto", "desktop", "server"), "Unsupported mode: " ~ mode ~ " (desktop|server|auto)");
        enforce(storage.among("file", "memory"), "Unsupported storage: " ~ storage ~ " (file|memory)");
        enforce(!tlsCertificate.length == !tlsKey.length, "tlsCertificate and tlsKey must be set together");
    }

    void apply(JSONValue json)
    {
        foreach (i, ref field; this.tupleof)
            if (auto v = __traits(identifier, AppConfig.tupleof[i]) in json.object)
            {
                static if (is(typeof(field) == string)) field = v.str;
                else field = v.integer.to!(typeof(field));
            }
    }

    /// DTABS_PORT, DTABS_BIND_ADDRESS, DTABS_DATA_DIR, ...
    void applyEnvironment(string[string] env)
    {
        foreach (i, ref field; this.tupleof)
            if (auto v = environmentName(__traits(identifier, AppConfig.tupleof[i])) in env)
                field = (*v).to!(typeof(field));
    }

    private static string environmentName(string key)
    {
        import std.ascii : isUpper;

        string name = "DTABS_";
        foreach (c; key)
        {
            if (c.isUpper) name ~= '_';
            name ~= c;
        }
        return name.toUpper;
    }
}
