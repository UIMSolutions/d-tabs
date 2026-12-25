/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.presentation.web.page_view;

import std.array : join;
import std.conv : to;
import std.traits : EnumMembers;
import std.typecons : Rebindable;
import uim.tabulator.application.dtos.app_info;
import uim.tabulator.application.dtos.tab_summary;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.language;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.services.tab_renderer;
import uim.tabulator.domain.types.tuning;
import uim.tabulator.ports.services.translator;

/// Data for the Diet templates.
struct PageView
{
    alias Info = AppInfo;
    static immutable languages = [EnumMembers!Language];
    static immutable techniques = [EnumMembers!Technique];

    Language language;
    string assetVersion;
    bool desktop;           /// exports go to a folder instead of a browser download
    string path = "/";      /// address of the page, for the language form
    string error, notice;   /// finished messages, empty = none
    string[] formats;
    TabSummary[] library;   /// start page
    string id;              /// editor
    Rebindable!(const Tablature) tab;   /// editor
    private Rebindable!(const TranslatorPort) translator;

    this(Language language, string assetVersion, const TranslatorPort translator)
    {
        this.language = language;
        this.assetVersion = assetVersion;
        this.translator = translator;
    }

    string t(string key, const(string)[] args...) const { return translator.text(language, key, args); }
    string message(const DomainException e) const { return t(e.key, e.args); }
    string code(Language l) const { return l; }
    string name(Language l) const { return l.nativeName; }
    string asset(string file) const { return "/assets/" ~ file ~ "?v=" ~ assetVersion; }

    string title(string raw) const { return raw.length ? raw : t("tab.untitled"); }
    string tuningName(string raw) const { return raw.length ? raw : t("tuning.custom"); }
    immutable(Tuning)[] tunings() const { return tuningCatalog; }
    string accept() const { return "." ~ formats.join(",."); }

    string staff() const { return renderStaff(tab); }
    string stringLabel(size_t i) const { return (tab.stringCount - i).to!string ~ " (" ~ tab.tuning.strings[i] ~ ")"; }
    /// Chord that suits any number of strings; the familiar E major for six.
    string sampleChord() const
    {
        if (tab.stringCount == 6) return "0 2 2 1 0 0";
        auto frets = new string[tab.stringCount];
        frets[] = "0";
        return frets.join(" ");
    }
    string techniqueLabel(Technique x) const
    {
        return t("technique." ~ x.to!string) ~ (x.symbol.length ? " (" ~ x.symbol ~ ")" : "");
    }
}
