/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.tests.tablature_test;

version (unittest):

import std.algorithm : canFind;
import std.array : replicate;
import std.exception : collectException;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.services.tab_renderer;
import uim.tabulator.domain.types.tab_column;
import uim.tabulator.domain.types.tuning;

private string failure(lazy void action)
{
    auto e = collectException!DomainException(action);
    return e is null ? null : e.key;
}

unittest // invariants
{
    auto t = new Tablature(" A\nB ", tuningCatalog[0]);
    assert(t.title == "A B");
    assert(failure(t.addBar()) == "error.bar");
    assert(failure(t.addNote(6, 0)) == "error.string");
    assert(failure(t.addNote(0, 25)) == "error.fretRange");
    assert(failure(t.addNote(0, -1)) == "error.fretRange");
    assert(failure(t.addColumn([0, 1])) == "error.valueCount");
    assert(failure(t.addNote(0, 3, Technique.hammerOn)) == "error.techniqueNeedsNote");
    assert(t.columns.length == 0, "failed operations must not change the tab");

    t.addNote(0, 3);
    assert(failure(t.addNote(1, 3, Technique.slideUp)) == "error.techniqueNeedsNote");
    t.addNote(0, 5, Technique.hammerOn);
    t.addBar();
    assert(failure(t.addBar()) == "error.bar");
    assert(failure(t.addNote(0, 5, Technique.pullOff)) == "error.techniqueNeedsNote");
    auto silent = new Note[6];
    silent[0].technique = Technique.bend;
    assert(failure(t.addNotes(silent)) == "error.techniqueWithoutNote");
    assert(t.removeLast && t.removeLast && t.removeLast && !t.removeLast);
    assert(failure(new Tablature("", Tuning("", null))) == "error.stringCount");
    assert(new Tablature("ü".replicate(300), tuningCatalog[0]).title == "ü".replicate(200));
}

unittest // same layout as the original program
{
    auto t = new Tablature("Demo", tuningCatalog[0]);
    t.addColumn([0, 2, 2, 1, 0, 0]);
    t.addNote(5, 12);
    t.addBar();
    t.addNote(1, 5);
    t.addNote(1, 7, Technique.hammerOn);
    t.addNote(1, 12, Technique.slideUp);
    t.addNote(1, 10, Technique.slideDown);
    t.addNote(1, 9, Technique.pullOff);
    t.addNote(0, 3, Technique.bend);
    t.addNote(2, 14, Technique.vibrato);
    t.addRest();
    assert(t.renderText == "Demo\n\n"
        ~ "e|--0--12--|--------------------------|\n"
        ~ "B|--0------|--------------------------|\n"
        ~ "G|--1------|--------------------------|\n"
        ~ "D|--2------|-------------------14~----|\n"
        ~ "A|--2------|--5h7/12\\10p9-------------|\n"
        ~ "E|--0------|---------------3b---------|\n\n");
    foreach (_; 0 .. 40) t.addNote(3, 10);
    assert(t.renderStaff.canFind("\n\n"), "long tabs are wrapped");
}
