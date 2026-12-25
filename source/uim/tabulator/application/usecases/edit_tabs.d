/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.application.usecases.edit_tabs;

import std.algorithm : filter, map, sort;
import std.array : array, join, split;
import std.conv : ConvException, to;
import std.path : baseName, extension, stripExtension;
import std.range : take;
import std.string : strip;
import std.uni : isAlphaNum, toLower;
import std.uuid : randomUUID;
import uim.tabulator.application.dtos.exported_file;
import uim.tabulator.application.dtos.tab_summary;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.types.tab_column;
import uim.tabulator.domain.types.tuning;
import uim.tabulator.ports.repositories.tab_repository;
import uim.tabulator.ports.services.tab_format;
import uim.tabulator.ports.usecases.tab_editor;

/// Every operation loads the tab, changes it and saves it. There is no session state, so any
/// number of windows can work on the library.
final class EditTabs : TabEditorPort
{
    private TabRepository tabs;
    private TabFormat[] tabFormats;

    this(TabRepository tabs, TabFormat[] tabFormats...)
    {
        this.tabs = tabs;
        this.tabFormats = tabFormats.dup;
    }

    TabSummary[] list() { return tabs.list.sort!((a, b) => a.modified > b.modified).array; }

    string create(string title, string tuningName)
    {
        foreach (t; tuningCatalog)
            if (t.name == tuningName) return add(new Tablature(title, t));
        throw new DomainException("error.tuning", [tuningName]);
    }

    const(Tablature) open(string id) { return tabs.load(id); }
    void rename(string id, string title) { change(id, t => t.rename(title)); }
    void remove(string id) { tabs.remove(id); }

    void addNote(string id, size_t stringIndex, int fret, Technique technique)
    {
        change(id, t => t.addNote(stringIndex, fret, technique));
    }

    void addChord(string id, string spec)
    {
        int[] frets;
        foreach (token; spec.split)
        {
            if (token == "x" || token == "X") { frets ~= Note.noFret; continue; }
            int fret = Note.noFret;
            try fret = token.to!int;
            catch (ConvException) {}
            if (fret < 0) throw new DomainException("error.fret", [token]);
            frets ~= fret;
        }
        change(id, t => t.addColumn(frets));
    }

    void addRest(string id) { change(id, t => t.addRest()); }
    void addBar(string id) { change(id, t => t.addBar()); }
    void undo(string id) { change(id, (t) { t.removeLast(); }); }
    void clear(string id) { change(id, t => t.clear()); }

    string[] formats() { return tabFormats.map!(f => f.extension).array; }

    string importFile(string fileName, const(ubyte)[] content)
    {
        immutable name = fileName.baseName;
        auto tab = formatFor(name.extension.length ? name.extension[1 .. $] : "").decode(content);
        if (!tab.title.length) tab.rename(name.stripExtension);
        return add(tab);
    }

    ExportedFile exportFile(string id, string format)
    {
        auto f = formatFor(format);
        const tab = tabs.load(id);
        return ExportedFile(safeName(tab.title) ~ "." ~ f.extension, f.encode(tab));
    }

    private void change(string id, scope void delegate(Tablature) action)
    {
        auto tab = tabs.load(id);
        action(tab);
        tabs.save(id, tab);
    }

    private string add(Tablature tab)
    {
        immutable id = randomUUID.toString.filter!(c => c != '-').to!string;
        tabs.save(id, tab);
        return id;
    }

    private TabFormat formatFor(string extension)
    {
        foreach (f; tabFormats)
            if (f.extension == extension.toLower) return f;
        throw new DomainException("error.format", [extension]);
    }

    /// Title as a file name that is valid on every system.
    private static string safeName(string title)
    {
        immutable name = title.map!(c => c.isAlphaNum || c == '-' || c == '_' ? c : ' ').to!string.split.join(" ").take(60).to!string.strip;
        return name.length ? name : "tab";
    }
}
