/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 *
 * Driven adapter: Guitar Pro 4 (.gp4) import/export, single guitar track.
 *
 * Mapping (our model has no rhythm, so every column becomes a quarter-note beat):
 *   column            <-> beat            bar line        <-> measure boundary
 *   empty column      <-> rest            tuning          <-> track tuning (MIDI pitches)
 *   h / p / slides    <-> legato / slide flag on the *previous* note of the same string
 *   bend / vibrato    <-> note effects
 * Import ignores everything else (rhythm values, dynamics, chords, tied/dead notes, extra tracks).
 * Guitar Pro 5-8 open and save .gp4, so use it as the exchange format.
 */
module uim.tabulator.persistence.mappers.gp4_format;

import std.algorithm : min, startsWith;
import std.array : appender;
import std.ascii : toUpper;
import std.uni : toLower;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.types.tab_column;
import uim.tabulator.domain.types.tuning;
import uim.tabulator.ports.services.tab_format;

// ---------------------------------------------------------------- byte helpers

private ubyte[] latin1(string s)
{
    ubyte[] r;
    foreach (dchar c; s) r ~= c < 256 ? cast(ubyte) c : cast(ubyte) '?';
    return r;
}

private string fromLatin1(const(ubyte)[] b)
{
    auto a = appender!string;
    foreach (x; b) a.put(cast(dchar) x);
    return a.data;
}

private struct Out
{
    ubyte[] buf;

    void u8(int v) { buf ~= cast(ubyte) v; }
    void i32(int v) { foreach (k; 0 .. 4) buf ~= cast(ubyte) ((v >> (8 * k)) & 0xFF); }
    void raw(const(ubyte)[] b) { buf ~= b; }

    /// byte length + fixed-size, zero-padded field
    void sizedString(string s, size_t size)
    {
        auto b = latin1(s);
        immutable n = min(b.length, size, cast(size_t) 255);
        u8(cast(int) n);
        raw(b[0 .. n]);
        foreach (_; n .. size) u8(0);
    }

    /// int (length + 1), byte length, chars
    void intString(string s)
    {
        auto b = latin1(s);
        immutable n = min(b.length, cast(size_t) 255);
        i32(cast(int) n + 1);
        u8(cast(int) n);
        raw(b[0 .. n]);
    }
}

private struct In
{
    const(ubyte)[] d;
    size_t p;

    void need(size_t n)
    {
        if (n > d.length - p)
            throw new DomainException("error.fileContent");
    }

    ubyte u8() { need(1); return d[p++]; }
    byte s8() { return cast(byte) u8(); }

    int i32()
    {
        need(4);
        immutable uint v = cast(uint) d[p] | (cast(uint) d[p + 1] << 8)
                         | (cast(uint) d[p + 2] << 16) | (cast(uint) d[p + 3] << 24);
        p += 4;
        return cast(int) v;
    }

    void skip(size_t n) { need(n); p += n; }

    size_t count(int v, int max)
    {
        if (v < 0 || v > max) throw new DomainException("error.fileContent");
        return v;
    }

    string sizedString(size_t size)
    {
        immutable n = u8();
        need(size);
        if (n > size) throw new DomainException("error.fileContent");
        auto s = fromLatin1(d[p .. p + n]);
        p += size;
        return s;
    }

    string intString()
    {
        immutable total = i32();
        if (total < 1) throw new DomainException("error.fileContent");
        return sizedString(total - 1);
    }
}

// ---------------------------------------------------------------- pitch helpers

private int pitchClass(string label)
{
    if (label.length == 0) throw new DomainException("error.stringName", [label]);
    int pc;
    switch (toUpper(label[0]))
    {
        case 'C': pc = 0;  break;
        case 'D': pc = 2;  break;
        case 'E': pc = 4;  break;
        case 'F': pc = 5;  break;
        case 'G': pc = 7;  break;
        case 'A': pc = 9;  break;
        case 'B': pc = 11; break;
        default: throw new DomainException("error.stringName", [label]);
    }
    if (label.length > 1)
    {
        if (label[1] == '#') ++pc;
        else if (label[1] == 'b') --pc;
    }
    return (pc + 12) % 12;
}

/// Open-string MIDI pitches, low -> high: first string = lowest matching pitch >= 35, then ascending.
private int[] openStringPitches(const(string)[] labels)
{
    int[] pitches;
    int prev = -1;
    foreach (l; labels)
    {
        immutable pc = pitchClass(l);
        int p = prev < 0 ? 35 : prev + 1;
        while (p % 12 != pc) ++p;
        pitches ~= p;
        prev = p;
    }
    return pitches;
}

/// highFirst = GP order (string 1 = highest).
private Tuning tuningFromPitches(const(int)[] highFirst)
{
    static immutable names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];
    string[] labels; // low -> high
    foreach_reverse (i, p; highFirst)
    {
        string nm = names[((p % 12) + 12) % 12];
        labels ~= (i == 0 ? toLower(nm) : nm); // highest string lower case
    }
    foreach (t; tuningCatalog)
    {
        if (t.strings.length != labels.length) continue;
        bool same = true;
        foreach (j, s; t.strings)
            if (toLower(s) != toLower(labels[j])) same = false;
        if (same) return t;
    }
    return Tuning("", labels.idup);
}

// ---------------------------------------------------------------- parsed structures

private struct GpNote
{
    int string; // 1 = highest
    int fret = -1;
    int type = 1; // 1 normal, 2 tied, 3 dead
    bool hammer, bend, vibrato;
    int slide;
}

private struct GpBeat { GpNote[] notes; }
private struct GpTrack { bool drums; int strings; int[7] tuning; }
private struct Link { int kind; int fret; } // kind: 0 none, 1 legato (h/p), 2 slide

// ---------------------------------------------------------------- the adapter

final class Gp4Format : TabFormat
{
    string extension() const { return "gp4"; }

    // ------------------------------------------------------------ export

    immutable(ubyte)[] encode(const Tablature tab)
    {
        immutable ns = tab.stringCount;
        if (ns > 7) throw new DomainException("error.gpStrings");
        auto pitches = openStringPitches(tab.tuning.strings);
        auto measures = splitMeasures(tab, ns);

        Out o;
        o.sizedString("FICHIER GUITAR PRO v4.00", 30);
        o.intString(tab.title);
        foreach (_; 0 .. 7) o.intString(""); // subtitle, artist, album, words, copyright, tab, instructions
        o.i32(0);                            // notice lines
        o.u8(0);                             // triplet feel
        o.i32(0);                            // lyrics: track
        foreach (_; 0 .. 5) { o.i32(0); o.i32(0); }
        o.i32(120);                          // tempo
        o.i32(0);                            // key
        o.u8(0);                             // octave
        foreach (ch; 0 .. 64)                // MIDI channels
        {
            o.i32(ch == 0 ? 25 : 0);
            foreach (v; [13, 8, 0, 0, 0, 0, 0, 0]) o.u8(v);
        }
        o.i32(cast(int) measures.length);
        o.i32(1);                            // tracks

        int prevBeats = -1;                  // measure headers: time signature n/4 = number of beats
        foreach (m; measures)
        {
            immutable beats = m.length > 32 ? 4 : cast(int) m.length;
            if (beats != prevBeats) { o.u8(0x03); o.u8(beats); o.u8(4); }
            else o.u8(0);
            prevBeats = beats;
        }

        o.u8(0);                             // track: flags
        o.sizedString("Guitar", 40);
        o.i32(cast(int) ns);
        foreach (i; 0 .. 7) o.i32(i < ns ? pitches[ns - 1 - i] : 0); // highest string first
        o.i32(1); o.i32(1); o.i32(2);        // port, channel, effect channel
        o.i32(24);                           // frets
        o.i32(0);                            // capo
        o.u8(255); o.u8(0); o.u8(0); o.u8(0);

        foreach (mi, m; measures)
        {
            o.i32(cast(int) m.length);
            foreach (i, col; m)
            {
                const(Note)[] next;
                if (i + 1 < m.length) next = m[i + 1].notes;
                else if (mi + 1 < measures.length) next = measures[mi + 1][0].notes;
                writeBeat(o, ns, col.notes, next);
            }
        }
        return o.buf.idup;
    }

    /// Bars split measures; without any bar line, measures are 4 columns long.
    private static const(TabColumn)[][] splitMeasures(const Tablature tab, size_t ns)
    {
        const(TabColumn)[][] ms;
        const(TabColumn)[] cur;
        bool hasBars;
        foreach (c; tab.columns) if (c.isBar) hasBars = true;
        foreach (c; tab.columns)
        {
            if (c.isBar)
            {
                if (cur.length) ms ~= cur;
                cur = null;
                continue;
            }
            cur ~= c;
            if (!hasBars && cur.length == 4) { ms ~= cur; cur = null; }
        }
        if (cur.length) ms ~= cur;
        if (ms.length == 0) ms = [[TabColumn(new Note[ns], false)]]; // GP needs one measure
        return ms;
    }

    private static void writeBeat(ref Out o, size_t ns, const(Note)[] notes, const(Note)[] next)
    {
        bool any;
        foreach (n; notes) if (n.fret >= 0) any = true;
        if (!any)
        {
            o.u8(0x40); o.u8(2); o.u8(0); // status = rest, duration = quarter
            o.u8(0);                      // no strings
            return;
        }

        ubyte sf;
        foreach (gs; 1 .. ns + 1) // GP string 1 = highest
            if (notes[ns - gs].fret >= 0) sf |= cast(ubyte) (1 << (7 - gs));
        o.u8(0); o.u8(0); o.u8(sf);

        foreach (gs; 1 .. ns + 1)
        {
            immutable s = ns - gs;
            immutable n = notes[s];
            if (n.fret < 0) continue;

            // h/p/slide are stored on the *source* note, i.e. the one before the target
            immutable link = next.length ? next[s].technique : Technique.none;
            ubyte f1, f2;
            if (n.technique == Technique.bend) f1 |= 0x01;
            if (link == Technique.hammerOn || link == Technique.pullOff) f1 |= 0x02;
            if (link == Technique.slideUp || link == Technique.slideDown) f2 |= 0x08;
            if (n.technique == Technique.vibrato) f2 |= 0x40;
            immutable fx = f1 != 0 || f2 != 0;

            o.u8(fx ? 0x28 : 0x20); // type+fret [+ effects]
            o.u8(1);                // normal note
            o.u8(n.fret);
            if (fx)
            {
                o.u8(f1); o.u8(f2);
                if (f1 & 0x01) writeBend(o);
                if (f2 & 0x08) o.u8(1); // shift slide
            }
        }
    }

    /// Whole-tone bend: best effort (point values: 25 per semitone, positions 0..60).
    private static void writeBend(ref Out o)
    {
        o.u8(1); o.i32(100); o.i32(3);
        foreach (pt; [[0, 0], [30, 50], [60, 50]]) { o.i32(pt[0]); o.i32(pt[1]); o.u8(0); }
    }

    // ------------------------------------------------------------ import

    Tablature decode(const(ubyte)[] data)
    {
        auto r = In(data);
        auto ver = r.sizedString(30);
        if (!ver.startsWith("FICHIER GUITAR PRO v4."))
            throw new DomainException("error.gpVersion");

        auto title = r.intString();
        foreach (_; 0 .. 7) r.intString();
        foreach (_; 0 .. r.count(r.i32(), 1000)) r.intString(); // notice lines
        r.u8();                                                 // triplet feel
        r.i32();                                                // lyrics: track
        foreach (_; 0 .. 5) { r.i32(); r.skip(r.count(r.i32(), 1 << 20)); }
        r.i32();                                                // tempo
        r.i32(); r.u8();                                        // key, octave
        r.skip(64 * 12);                                        // MIDI channels

        immutable measureCount = r.count(r.i32(), 10_000);
        immutable trackCount = r.count(r.i32(), 64);
        foreach (_; 0 .. measureCount) skipMeasureHeader(r);

        GpTrack[] tracks;
        foreach (_; 0 .. trackCount) tracks ~= readTrack(r);

        int chosen = -1;
        foreach (i, t; tracks)
            if (!t.drums && t.strings >= 4) { chosen = cast(int) i; break; }
        if (chosen < 0)
            throw new DomainException("error.gpTrack");

        GpBeat[][] chosenMeasures;
        foreach (m; 0 .. measureCount)
        {
            GpBeat[] beats;
            foreach (ti, t; tracks)
            {
                immutable beatCount = r.count(r.i32(), 4096);
                foreach (_; 0 .. beatCount)
                {
                    auto b = readBeat(r, t.strings);
                    if (cast(int) ti == chosen) beats ~= b;
                }
            }
            chosenMeasures ~= beats;
        }

        immutable ns = tracks[chosen].strings;
        auto tab = new Tablature(title, tuningFromPitches(tracks[chosen].tuning[0 .. ns]));
        auto link = new Link[ns];

        foreach (mi, beats; chosenMeasures)
        {
            if (mi > 0)
            {
                if (tab.canAddBar) tab.addBar();
            }
            foreach (b; beats)
            {
                auto notes = new Note[ns];
                auto nextLink = new Link[ns];
                bool any;
                foreach (gn; b.notes)
                {
                    immutable s = ns - gn.string;
                    if (gn.type == 2 || gn.type == 3 || gn.fret < 0 || gn.fret > Tablature.maxFret)
                        continue; // tied / dead / out of range: not representable
                    auto t = Technique.none;
                    if (link[s].kind == 1)
                        t = gn.fret >= link[s].fret ? Technique.hammerOn : Technique.pullOff;
                    else if (link[s].kind == 2)
                        t = gn.fret >= link[s].fret ? Technique.slideUp : Technique.slideDown;
                    if (t == Technique.none && gn.bend) t = Technique.bend;
                    if (t == Technique.none && gn.vibrato) t = Technique.vibrato;
                    if (isConnecting(t) && !tab.canConnect(s)) t = Technique.none;
                    notes[s] = Note(gn.fret, t);
                    any = true;
                    if (gn.hammer) nextLink[s] = Link(1, gn.fret);
                    else if (gn.slide == 1 || gn.slide == 2) nextLink[s] = Link(2, gn.fret);
                }
                link = nextLink;
                if (any) tab.addNotes(notes);
                else tab.addRest();
            }
        }
        return tab;
    }

    private static void skipMeasureHeader(ref In r)
    {
        immutable f = r.u8();
        if (f & 0x01) r.u8();                                   // numerator
        if (f & 0x02) r.u8();                                   // denominator
        if (f & 0x08) r.u8();                                   // repeat close
        if (f & 0x10) r.u8();                                   // alternative ending
        if (f & 0x20) { r.intString(); r.skip(4); }             // marker + colour
        if (f & 0x40) r.skip(2);                                // key signature
    }

    private static GpTrack readTrack(ref In r)
    {
        GpTrack t;
        t.drums = (r.u8() & 0x01) != 0;
        r.sizedString(40);
        immutable n = r.i32();
        if (n < 0 || n > 7) throw new DomainException("error.fileContent");
        t.strings = n;
        foreach (i; 0 .. 7) t.tuning[i] = r.i32();              // highest string first
        r.skip(5 * 4);                                          // port, channel, effect channel, frets, capo
        r.skip(4);                                              // colour
        return t;
    }

    private static GpBeat readBeat(ref In r, int ns)
    {
        GpBeat b;
        immutable flags = r.u8();
        if (flags & 0x40) r.u8();                               // status: empty / rest
        r.s8();                                                 // duration
        if (flags & 0x20) r.i32();                              // tuplet
        if (flags & 0x02) skipChord(r);
        if (flags & 0x04) r.intString();                        // beat text
        if (flags & 0x08) skipBeatEffects(r);
        if (flags & 0x10) skipMixTableChange(r);
        immutable sf = r.u8();
        foreach (gs; 1 .. ns + 1)
            if (sf & (1 << (7 - gs))) b.notes ~= readNote(r, gs);
        return b;
    }

    private static GpNote readNote(ref In r, int guitarString)
    {
        GpNote n;
        n.string = guitarString;
        immutable flags = r.u8();
        if (flags & 0x20) n.type = r.u8();
        if (flags & 0x01) r.skip(2);                            // time-independent duration + tuplet
        if (flags & 0x10) r.u8();                               // dynamic
        if (flags & 0x20) n.fret = r.s8();
        if (flags & 0x80) r.skip(2);                            // fingering
        if (flags & 0x08)
        {
            immutable f1 = r.u8();
            immutable f2 = r.u8();
            if (f1 & 0x01) { n.bend = true; skipBend(r); }
            if (f1 & 0x10) r.skip(4);                           // grace note
            if (f2 & 0x04) r.u8();                              // tremolo picking
            if (f2 & 0x08) n.slide = r.s8();
            if (f2 & 0x10) r.u8();                              // harmonic
            if (f2 & 0x20) r.skip(2);                           // trill
            n.hammer = (f1 & 0x02) != 0;
            n.vibrato = (f2 & 0x40) != 0;
        }
        return n;
    }

    private static void skipBend(ref In r)
    {
        r.u8();                                                 // type
        r.i32();                                                // height
        foreach (_; 0 .. r.count(r.i32(), 1000)) r.skip(9);     // position, value, vibrato
    }

    private static void skipChord(ref In r)
    {
        immutable header = r.u8();
        if ((header & 0x01) == 0)
        {
            r.intString();
            if (r.i32() != 0) r.skip(6 * 4);
        }
        else
            r.skip(106);
    }

    private static void skipBeatEffects(ref In r)
    {
        immutable f1 = r.u8();
        immutable f2 = r.u8();
        if (f1 & 0x20) r.u8();                                  // slap / tap / pop
        if (f2 & 0x04) skipBend(r);                             // tremolo bar
        if (f1 & 0x40) r.skip(2);                               // stroke
        if (f2 & 0x02) r.u8();                                  // pick stroke
    }

    private static void skipMixTableChange(ref In r)
    {
        byte[7] v;
        foreach (i; 0 .. 7) v[i] = r.s8();                      // instrument, volume, balance, chorus, reverb, phaser, tremolo
        immutable tempo = r.i32();
        foreach (i; 1 .. 7) if (v[i] >= 0) r.u8();              // durations
        if (tempo >= 0) r.u8();
        r.u8();                                                 // "apply to all tracks" flags
    }
}
