/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.services.tab_renderer;

import std.algorithm : map, max, maxElement;
import std.array : appender, Appender, replicate;
import std.conv : to;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.types.tab_column;

private struct Cell
{
    string[] texts;     /// per string, low -> high; null = not played
    size_t width = 1;
    bool connects;      /// contains a connecting technique: no gap to the previous column
    bool isBar;
}

/// Renders the staff lines as ASCII tablature, highest string on top, wrapped at `lineWidth`.
string renderStaff(const Tablature tab, size_t lineWidth = 64)
{
    immutable labelWidth = tab.tuning.strings.map!(s => s.length).maxElement;
    auto o = appender!string;
    Cell[] line;
    size_t used;

    void flush()
    {
        foreach_reverse (s, label; tab.tuning.strings)
        {
            o.put(label);
            o.put(' '.replicated(labelWidth - label.length));
            o.put('|');
            foreach (i, ref c; line)
            {
                put(o, '-', gap(c, i == 0));
                immutable text = c.isBar ? "|" : c.texts[s];
                o.put(text);
                put(o, '-', c.width - text.length);
            }
            o.put(line.length && line[$ - 1].isBar ? "\n" : "-|\n");
        }
        o.put('\n');
        line = null;
        used = 0;
    }

    foreach (ref column; tab.columns)
    {
        auto c = layout(column);
        if (line.length && used + gap(c, false) + c.width > lineWidth)
        {
            // A bar line at the end would look like the closing mark, so it starts the next line.
            immutable carry = line.length > 1 && line[$ - 1].isBar;
            if (carry) line = line[0 .. $ - 1];
            flush();
            if (carry) { line = [Cell(null, 1, false, true)]; used = 3; }
        }
        used += gap(c, line.length == 0) + c.width;
        line ~= c;
    }
    if (line.length || !tab.columns.length) flush();
    return o.data;
}

/// Title, blank line, staff: the complete text file.
string renderText(const Tablature tab) { return tab.title ~ "\n\n" ~ renderStaff(tab); }

private string replicated(char c, size_t n) { return [c].idup.replicate(n); }

private void put(ref Appender!string o, char c, size_t n) { foreach (_; 0 .. n) o.put(c); }

private size_t gap(ref const Cell c, bool first) { return c.connects && !first ? 0 : 2; }

private Cell layout(ref const TabColumn column)
{
    Cell c;
    if (column.isBar) { c.isBar = true; return c; }
    c.texts.length = column.notes.length;
    foreach (n; column.notes)
        if (n.technique.isConnecting) c.connects = true;
    foreach (s, n; column.notes)
    {
        if (!n.played) continue;
        immutable fret = n.fret.to!string;
        if (n.technique.isConnecting) c.texts[s] = n.technique.symbol ~ fret;
        // Connecting columns follow without a gap: the dash keeps "12" and "5" from becoming "125".
        else c.texts[s] = (c.connects ? "-" : "") ~ fret ~ n.technique.symbol;
        c.width = max(c.width, c.texts[s].length);
    }
    return c;
}
