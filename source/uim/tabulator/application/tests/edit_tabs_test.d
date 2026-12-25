/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.application.tests.edit_tabs_test;

version (unittest):

import std.exception : collectException;
import std.string : representation;
import uim.tabulator.application.usecases.edit_tabs;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.persistence.mappers.json_format;
import uim.tabulator.persistence.mappers.text_format;
import uim.tabulator.persistence.repositories.memory_tab_repository;

unittest
{
    auto e = new EditTabs(new MemoryTabRepository, new JsonFormat, new TextFormat);
    assert(collectException!DomainException(e.create("x", "Nope")).key == "error.tuning");
    immutable id = e.create("AC/DC: ../Riff", "Drop D");
    e.addChord(id, "x 0  2 2 1 0");
    e.addNote(id, 1, 2, Technique.hammerOn);
    e.addBar(id);
    e.addRest(id);
    assert(e.open(id).columns.length == 4);
    foreach (bad; ["0 0 0 0 0 -1", "0 0 0 0 0 z", "0 0 0 0 0 99999999999"])
        assert(collectException!DomainException(e.addChord(id, bad)).key == "error.fret");
    assert(collectException!DomainException(e.addChord(id, "0 0")).key == "error.valueCount");
    e.undo(id);
    assert(e.open(id).columns.length == 3);

    auto file = e.exportFile(id, "txt");
    assert(file.name == "AC DC Riff.txt", file.name);
    immutable copy = e.importFile("C:/x/Copy.TXT", file.content);
    assert(copy != id && e.open(copy).title == "AC/DC: ../Riff");
    immutable named = e.importFile("My song.txt", "e|-1-|\nB|-1-|\nG|-1-|\nD|-1-|".representation);
    assert(e.open(named).title == "My song" && e.open(named).tuning.name == "");
    assert(collectException!DomainException(e.importFile("a.gp5", null)).key == "error.format");
    assert(e.list.length == 3);
    e.clear(id);
    e.rename(id, "New");
    assert(e.open(id).columns.length == 0 && e.open(id).title == "New");
    e.remove(id);
    assert(collectException!TabNotFoundException(e.open(id)) !is null);
}
