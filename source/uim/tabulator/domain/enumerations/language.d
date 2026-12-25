/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.enumerations.language;

/// Supported languages; the value is the ISO 639-1 code.
enum Language : string
{
    german   = "de",
    english  = "en",
    japanese = "ja",
    french   = "fr",
    spanish  = "es",
    turkish  = "tr",
}

/// Name of the language in that language (for the selector).
string nativeName(Language language) pure nothrow @nogc @safe
{
    final switch (language)
    {
        case Language.german:   return "Deutsch";
        case Language.english:  return "English";
        case Language.japanese: return "日本語";
        case Language.french:   return "Français";
        case Language.spanish:  return "Español";
        case Language.turkish:  return "Türkçe";
    }
}

/// Recognises "de", "de-AT", "de_DE.UTF-8" etc.; false for unsupported languages.
bool tryParseLanguage(string tag, out Language language) pure @safe
{
    import std.string : strip, toLower;
    import std.traits : EnumMembers;

    immutable t = tag.strip.toLower;
    static foreach (candidate; EnumMembers!Language)
        if (t.length >= 2 && t[0 .. 2] == cast(string) candidate
            && (t.length == 2 || t[2] == '-' || t[2] == '_' || t[2] == '.'))
        {
            language = candidate;
            return true;
        }
    return false;
}
