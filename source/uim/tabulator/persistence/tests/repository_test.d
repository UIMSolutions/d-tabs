/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.tests.repository_test;

version (unittest):

import std.algorithm : canFind, map, sort;
import std.array : array;
import std.conv : to;
import std.exception : collectException;
import std.file : exists, mkdirRecurse, readText, rmdirRecurse, tempDir, write;
import std.path : buildPath;
import std.process : thisProcessID;
import std.string : representation, strip;
import std.traits : EnumMembers;
import uim.tabulator.application.dtos.exported_file;
import uim.tabulator.application.services.translation_service;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.language;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.types.tuning;
import uim.tabulator.persistence.repositories.embedded_translation_repository;
import uim.tabulator.persistence.repositories.file_language_repository;
import uim.tabulator.persistence.repositories.file_tab_repository;
import uim.tabulator.persistence.repositories.file_translation_repository;
import uim.tabulator.persistence.repositories.memory_tab_repository;
import uim.tabulator.persistence.storages.folder_export_storage;
import uim.tabulator.ports.repositories.tab_repository;

private TabRepository[] repositories(TabRepository[] all...) { return all.dup; }

private string testDir(string name)
{
    immutable dir = tempDir.buildPath("d-tabs-" ~ name ~ "-" ~ thisProcessID.to!string);
    dir.mkdirRecurse;
    return dir;
}

unittest // both libraries behave the same
{
    immutable dir = testDir("library");
    scope (exit) dir.rmdirRecurse;
    enum id = "0123456789abcdef0123456789abcdef";
    foreach (r; repositories(new MemoryTabRepository, new FileTabRepository(dir)))
    {
        auto t = new Tablature("One", tuningCatalog[2]);
        t.addNote(0, 1);
        r.save(id, t);
        t.addNote(0, 2);
        assert(r.load(id).columns.length == 1, "stored tabs are independent copies");
        r.save(id, t);
        assert(r.list.length == 1 && r.list[0].columns == 2 && r.list[0].title == "One" && r.list[0].tuning == "DADGAD");
        r.remove(id);
        assert(r.list.length == 0);
        foreach (bad; [id, "", "../../etc/passwd", "..%2f"])
        {
            assert(collectException!TabNotFoundException(r.load(bad)) !is null);
            assert(collectException!TabNotFoundException(r.remove(bad)) !is null);
        }
    }
}

unittest // damaged files do not hide the library; a new instance reads existing files
{
    immutable dir = testDir("damaged");
    scope (exit) dir.rmdirRecurse;
    new FileTabRepository(dir).save("0123456789abcdef0123456789abcdef", new Tablature("Good", tuningCatalog[0]));
    dir.buildPath("ffffffffffffffffffffffffffffffff.json").write("{broken");
    dir.buildPath("notes.json").write("{}");
    assert(new FileTabRepository(dir).list.map!(e => e.title).array == ["Good"]);
}

unittest // exports never overwrite, language choice is remembered
{
    immutable dir = testDir("export");
    scope (exit) dir.rmdirRecurse;
    auto s = new FolderExportStorage(dir);
    immutable a = s.store(ExportedFile("Song.txt", "1".representation));
    immutable b = s.store(ExportedFile("Song.txt", "2".representation));
    assert(a.readText == "1" && b.readText == "2" && b == dir.buildPath("Song (1).txt"));

    auto l = new FileLanguageRepository(dir.buildPath("sub", "language"));
    Language language;
    assert(!l.load(language));
    l.save(Language.japanese);
    assert(l.load(language) && language == Language.japanese);
}

unittest // all languages have the same, non-empty keys and the same placeholders
{
    import std.regex : matchAll, regex;
    static string[] placeholders(string s) { return s.matchAll(regex(`%\d`)).map!(m => m.hit).array.sort.array; }

    auto repo = new EmbeddedTranslationRepository;
    auto english = repo.load(Language.english);
    foreach (l; EnumMembers!Language)
    {
        auto catalog = repo.load(l);
        assert(catalog.keys.sort.array == english.keys.sort.array, l);
        foreach (key, value; catalog)
            assert(value.strip.length && placeholders(value) == placeholders(english[key]), l ~ ": " ~ key);
    }
}

unittest // negotiation, fallback, arguments, overriding files
{
    immutable dir = testDir("i18n");
    scope (exit) dir.rmdirRecurse;
    dir.buildPath("fr.json").write(`{"help.title":"Mode d'emploi"}`);
    auto t = new TranslationService(new EmbeddedTranslationRepository, new FileTranslationRepository(dir));
    assert(t.negotiate("it, tr;q=0.4, fr-CH;q=0.9", Language.english) == Language.french);
    assert(t.negotiate("es;q=0, ja;q=0.1", Language.english) == Language.japanese);
    assert(t.negotiate("", Language.turkish) == Language.turkish);
    assert(t.text(Language.german, "missing.key") == "missing.key");
    assert(t.text(Language.english, "error.valueCount", ["6", "2"]) == "Expected 6 values, got 2.");
    assert(t.text(Language.french, "help.title") == "Mode d'emploi");
    assert(t.text(Language.german, "help.title") == "Hilfe");
}
