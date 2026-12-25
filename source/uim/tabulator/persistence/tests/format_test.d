/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.tests.format_test;

version (unittest):

import std.exception : collectException;
import std.string : representation;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.services.tab_renderer;
import uim.tabulator.domain.types.tuning;
import uim.tabulator.persistence.mappers.gp4_format;
import uim.tabulator.persistence.mappers.json_format;
import uim.tabulator.persistence.mappers.text_format;
import uim.tabulator.ports.services.tab_format;

private TabFormat[] formats(TabFormat[] all...) { return all.dup; }

private Tablature sample()
{
    auto t = new Tablature("Demo äöü", tuningCatalog[0]);
    t.addColumn([0, 2, 2, 1, 0, 0]);
    t.addNote(5, 12);
    t.addBar();
    t.addNote(1, 5);
    t.addNote(1, 7, Technique.hammerOn);
    t.addNote(0, 3, Technique.bend);
    t.addNote(2, 4, Technique.vibrato);
    return t;
}

unittest // export -> import is stable in all formats, damaged files fail cleanly
{
    foreach (f; formats(new JsonFormat, new TextFormat, new Gp4Format))
    {
        auto data = f.encode(sample);
        auto back = f.decode(data);
        assert(back.renderText == sample.renderText, f.extension);
        assert(back.tuning.name == "Standard", f.extension);
        assert(f.decode(f.encode(new Tablature("", tuningCatalog[1]))).tuning.strings == tuningCatalog[1].strings);
        assert(collectException!DomainException(f.decode([0xff, 0xfe, 0x00])) !is null, f.extension);
    }
    auto gp = new Gp4Format;
    auto data = gp.encode(sample);
    foreach (n; 0 .. data.length) // every truncation
        assert(collectException!DomainException(gp.decode(data[0 .. n])) !is null);
}

unittest // JSON: version 1 is still readable, wrong content is rejected
{
    auto f = new JsonFormat;
    enum head = `{"title":"old","tuning":"Standard","strings":["E","A","D","G","B","e"],"columns":`;
    auto old = f.decode((head ~ `[[0,2,2,1,0,0],[-1,-1,-1,-1,-1,3]]}`).representation);
    assert(old.columns.length == 2 && old.columns[1].notes[5].fret == 3);
    foreach (bad; [`[[0]]}`, `[[0,2,2,1,0,99999999999]]}`, `[{"bar":true}]}`, `[7]}`, `[{"frets":[0,0,0,0,0,0]}]}`,
                   `[{"frets":[0,0,0,0,0,0],"techniques":["x","none","none","none","none","none"]}]}`, `[`])
        assert(collectException!DomainException(f.decode((head ~ bad).representation)) !is null, bad);
}

unittest // hand-written text from other programs
{
    auto f = new TextFormat;
    auto t = f.decode("e|-----0-----|\nB|----1------|\nG|---0-------|\nD|--2--------|\nA|-3---------|\nE|-----------|\n".representation);
    assert(t.columns.length == 5);
    auto e = collectException!DomainException(f.decode("just text".representation));
    assert(e.key == "error.noTabLines");
    assert(collectException!DomainException(f.decode("e|-99999999999-|\nB|-|\nG|-|\nD|-|\n".representation)).key == "error.fret");
}

unittest // a plain note next to a hammer-on stays separate from the number before it
{
    import uim.tabulator.domain.types.tab_column : Note;
    auto t = new Tablature("T", tuningCatalog[0]);
    t.addColumn([12, 5, -1, -1, -1, -1]);
    t.addNotes([Note(5), Note(7, Technique.hammerOn), Note(), Note(), Note(), Note()]);
    auto f = new TextFormat;
    auto back = f.decode(f.encode(t));
    assert(back.columns.length == 2 && back.columns[1].notes[0].fret == 5 && back.columns[1].notes[1].fret == 7);
}
