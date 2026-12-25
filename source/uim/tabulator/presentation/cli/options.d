/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.presentation.cli.options;

import std.algorithm : map;
import std.array : join;
import std.format : format;
import std.getopt : getopt;
import std.process : environment;
import std.traits : EnumMembers;
import uim.tabulator.application.dtos.app_info;
import uim.tabulator.domain.enumerations.language;
import uim.tabulator.infrastructure.configuration.app_config;
import uim.tabulator.ports.services.translator;

struct CliOptions
{
    bool help, showVersion;
    bool languageGiven;     /// --lang was given (takes precedence over the saved choice)
}

/// Applies the command line to the configuration; throws on unknown options.
CliOptions parseCommandLine(string[] args, ref AppConfig config)
{
    CliOptions o;
    string language;
    getopt(args, "mode|m", &config.mode, "port|p", &config.port, "bind|b", &config.bindAddress,
           "data|d", &config.dataDir, "lang|l", &language, "help|h", &o.help, "version|v", &o.showVersion);
    if (args.length > 1) throw new Exception("Unexpected argument: " ~ args[1]);
    if (language.length) { config.language = language; o.languageGiven = true; }
    Language parsed;
    if (config.language != "auto" && !tryParseLanguage(config.language, parsed))
        throw new Exception("Unsupported language: " ~ config.language ~ " (" ~ languageCodes ~ ")");
    config.validate();
    return o;
}

/// Language for console output: configuration, else system language, else English.
Language consoleLanguage(string configured)
{
    Language l;
    if (tryParseLanguage(configured, l)) return l;
    foreach (name; ["LC_ALL", "LC_MESSAGES", "LANG"])
    {
        immutable v = environment.get(name, "");
        if (v.length) return tryParseLanguage(v, l) ? l : Language.english;
    }
    return Language.english;
}

string helpText(const TranslatorPort t, Language l)
{
    return format("%s %s\n%s\n\n%s: d-tabs [--mode=desktop|server] [--port=8766] [--bind=127.0.0.1] [--data=DIR] [--lang=%s]\n\n"
        ~ "  -m, --mode     %s\n  -p, --port     %s\n  -b, --bind     %s\n  -d, --data     %s\n"
        ~ "  -l, --lang     %s\n  -h, --help     %s\n  -v, --version  %s\n",
        AppInfo.name, AppInfo.appVersion, t.text(l, "about.description"), t.text(l, "cli.usage"), languageCodes,
        t.text(l, "cli.mode"), t.text(l, "cli.port"), t.text(l, "cli.bind"), t.text(l, "cli.data"),
        t.text(l, "cli.lang"), t.text(l, "cli.help"), t.text(l, "cli.version"));
}

string versionText(const TranslatorPort t, Language l)
{
    return format("%s %s\n%s: %s\n%s: %s\n%s: %s",
        AppInfo.name, AppInfo.appVersion,
        t.text(l, "about.author"), AppInfo.author,
        t.text(l, "about.copyright"), AppInfo.copyright,
        t.text(l, "about.license"), AppInfo.license);
}

private string languageCodes() { return [EnumMembers!Language].map!(l => cast(string) l).join("|"); }
