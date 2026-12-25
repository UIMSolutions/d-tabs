/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.repositories.file_language_repository;

import std.file : exists, mkdirRecurse, readText, write;
import std.path : dirName;
import uim.tabulator.domain.enumerations.language;
import uim.tabulator.ports.repositories.language_repository;

final class FileLanguageRepository : LanguageRepository
{
    private string path;

    this(string path) { this.path = path; }

    bool load(out Language language)
    {
        try return path.exists && tryParseLanguage(path.readText, language);
        catch (Exception) return false;
    }

    void save(Language language)
    {
        path.dirName.mkdirRecurse;
        path.write(cast(string) language ~ "\n");
    }
}
