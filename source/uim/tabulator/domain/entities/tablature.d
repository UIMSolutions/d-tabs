/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.entities.tablature;

import std.conv : to;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.types.tab_column;
import uim.tabulator.domain.types.tuning;

/// Aggregate root. Enforces its own invariants.
final class Tablature
{
    enum maxFret = 24;
    enum maxStrings = 12;
    enum maxColumns = 20_000;
    enum maxTitle = 200;

    private string _title;
    private Tuning _tuning;
    private TabColumn[] _columns;

    this(string title, Tuning tuning)
    {
        if (tuning.strings.length == 0 || tuning.strings.length > maxStrings)
            throw new DomainException("error.stringCount");
        foreach (s; tuning.strings)
            if (s.length == 0 || s.length > 3) throw new DomainException("error.stringName", [s]);
        _tuning = tuning;
        rename(title);
    }

    @property string title() const { return _title; }
    @property const(Tuning) tuning() const { return _tuning; }
    @property size_t stringCount() const { return _tuning.strings.length; }
    @property const(TabColumn)[] columns() const { return _columns; }

    /// The title is a single line; it may be empty.
    void rename(string title)
    {
        import std.array : appender;
        import std.range : take;
        import std.string : strip;
        import std.uni : isControl;

        auto clean = appender!string;
        foreach (dchar c; title.take(maxTitle)) clean.put(c.isControl ? ' ' : c);
        _title = clean.data.strip;
    }

    void addColumn(const(int)[] frets)
    {
        auto notes = new Note[frets.length];
        foreach (i, f; frets) notes[i].fret = f;
        addNotes(notes);
    }

    void addNotes(const(Note)[] notes)
    {
        if (notes.length != stringCount)
            throw new DomainException("error.valueCount", [stringCount.to!string, notes.length.to!string]);
        foreach (s, n; notes)
        {
            if (n.fret < Note.noFret || n.fret > maxFret)
                throw new DomainException("error.fretRange", [maxFret.to!string]);
            if (!n.played && n.technique != Technique.none)
                throw new DomainException("error.techniqueWithoutNote");
            if (n.technique.isConnecting && !canConnect(s))
                throw new DomainException("error.techniqueNeedsNote", [n.technique.symbol]);
        }
        append(TabColumn(notes.dup));
    }

    void addNote(size_t stringIndex, int fret, Technique technique = Technique.none)
    {
        if (stringIndex >= stringCount) throw new DomainException("error.string");
        if (fret < 0) throw new DomainException("error.fretRange", [maxFret.to!string]);
        auto notes = new Note[stringCount];
        notes[stringIndex] = Note(fret, technique);
        addNotes(notes);
    }

    void addRest() { append(TabColumn(new Note[stringCount])); }

    void addBar()
    {
        if (!canAddBar) throw new DomainException("error.bar");
        append(TabColumn(null, true));
    }

    bool canAddBar() const { return _columns.length && !_columns[$ - 1].isBar; }

    /// Was this string played in the directly preceding column?
    bool canConnect(size_t stringIndex) const
    {
        return canAddBar && _columns[$ - 1].notes[stringIndex].played;
    }

    bool removeLast()
    {
        if (_columns.length == 0) return false;
        _columns = _columns[0 .. $ - 1];
        return true;
    }

    void clear() { _columns = null; }

    private void append(TabColumn c)
    {
        if (_columns.length >= maxColumns) throw new DomainException("error.tooLong", [maxColumns.to!string]);
        _columns ~= c;
    }
}
