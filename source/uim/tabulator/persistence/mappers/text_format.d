/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 *
 * Driven adapter: plain-text tab import/export (.txt).
 * Export = the ASCII rendering. Import is tolerant: it reads tabs written by hand or
 * exported from other tools (e|---5h7---|), ignoring dash spacing.
 */
module uim.tabulator.persistence.mappers.text_format;

import std.algorithm : equal, map, maxElement, sort, uniq;
import std.ascii : isDigit;
import std.conv : ConvException, to;
import std.regex;
import std.string : representation, splitLines, strip, stripRight;
import std.utf : UTFException, validate;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.services.tab_renderer;
import uim.tabulator.domain.types.tab_column;
import uim.tabulator.domain.types.tuning;
import uim.tabulator.ports.services.tab_format;

private struct TabLine
{
    string label;
    string body;
}

// label | body (only characters that occur in tablature)
private enum tabLineRe = ctRegex!(`^\s*([A-Ga-g][#b]?)\s*\|([-0-9hpbrsx/\\~|^ ().*=:]*)$`);

final class TextFormat : TabFormat
{
    string extension() const { return "txt"; }

    immutable(ubyte)[] encode(const Tablature tab) { return tab.renderText.representation; }

    Tablature decode(const(ubyte)[] data)
    {
        auto text = cast(string) data.idup;
        try validate(text);
        catch (UTFException) throw new DomainException("error.fileContent");
        return parse(text);
    }

    static Tablature parse(string text)
    {
        string title;
        bool haveTitle;
        TabLine[][] blocks;
        TabLine[] cur;

        foreach (raw; text.splitLines())
        {
            auto m = matchFirst(raw, tabLineRe);
            if (m)
                cur ~= TabLine(m[1], m[2]);
            else
            {
                if (cur.length) { blocks ~= cur; cur = null; }
                if (!haveTitle && blocks.length == 0 && raw.strip().length)
                {
                    title = raw.strip();
                    haveTitle = true;
                }
            }
        }
        if (cur.length) blocks ~= cur;

        if (blocks.length == 0)
            throw new DomainException("error.noTabLines");
        immutable n = blocks[0].length;
        if (n < 4)
            throw new DomainException("error.tooFewLines");
        foreach (b; blocks)
            if (b.length != n)
                throw new DomainException("error.unevenLines");

        string[] labels; // low -> high
        foreach_reverse (l; blocks[0]) labels ~= l.label;

        auto tab = new Tablature(title, tuningFor(labels));
        foreach (b; blocks) parseBlock(tab, b);
        return tab;
    }

    private static Tuning tuningFor(string[] labels)
    {
        foreach (t; tuningCatalog)
            if (t.strings.equal(labels)) return t;
        return Tuning("", labels.idup);
    }

    private static void parseBlock(Tablature tab, const(TabLine)[] block)
    {
        immutable n = block.length;
        string[] rows; // top row = highest string
        foreach (l; block) rows ~= l.body.stripRight();
        immutable w = rows.map!(r => r.length).maxElement;

        // notes: every number starts a note; its column is the start position
        Note[][size_t] notesAt;
        foreach (row; 0 .. n)
        {
            immutable s = n - 1 - row;
            auto line = rows[row];
            size_t i = 0;
            while (i < line.length)
            {
                if (!line[i].isDigit) { ++i; continue; }
                size_t j = i;
                while (j < line.length && line[j].isDigit) ++j;
                int fret;
                try fret = line[i .. j].to!int;
                catch (ConvException) throw new DomainException("error.fret", [line[i .. j]]);

                auto tech = Technique.none;
                if (i > 0)
                    switch (line[i - 1])
                    {
                        case 'h':  tech = Technique.hammerOn;  break;
                        case 'p':  tech = Technique.pullOff;   break;
                        case '/':  tech = Technique.slideUp;   break;
                        case '\\': tech = Technique.slideDown; break;
                        default: break;
                    }
                if (tech == Technique.none && j < line.length)
                {
                    if (line[j] == 'b') tech = Technique.bend;
                    else if (line[j] == '~') tech = Technique.vibrato;
                }
                if (i !in notesAt) notesAt[i] = new Note[n];
                notesAt[i][s] = Note(fret, tech);
                i = j;
            }
        }

        // bar lines: '|' on every string at the same position (the last index is the closing mark)
        bool[size_t] barAt;
        foreach (i; 0 .. w)
        {
            if (i + 1 >= w) break;
            bool all = true;
            foreach (r; rows)
                if (i >= r.length || r[i] != '|') { all = false; break; }
            if (all) barAt[i] = true;
        }

        size_t[] positions = notesAt.keys ~ barAt.keys;
        auto sorted = positions.sort();
        foreach (p; sorted.uniq())
        {
            if (p in barAt)
            {
                if (tab.canAddBar) tab.addBar();
                continue;
            }
            auto ns = notesAt[p];
            foreach (s, ref nn; ns)
                if (isConnecting(nn.technique) && !tab.canConnect(s))
                    nn.technique = Technique.none; // be tolerant with foreign tabs
            tab.addNotes(ns);
        }
    }
}
