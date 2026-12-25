/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.repositories.file_tab_repository;

import std.algorithm : all;
import std.ascii : isHexDigit;
import std.datetime.systime : SysTime;
import std.file : dirEntries, exists, isFile, mkdirRecurse, readFile = read, removeFile = remove, rename,
    SpanMode, timeLastModified, writeFile = write;
import std.path : baseName, buildPath, stripExtension;
import uim.tabulator.application.dtos.tab_summary;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.persistence.mappers.json_format;
import uim.tabulator.ports.repositories.tab_repository;

/// Library in a directory, one JSON file per tab (<id>.json).
final class FileTabRepository : TabRepository
{
    private struct Cached { SysTime modified; TabSummary summary; }
    private string directory;
    private JsonFormat format;
    private Cached[string] cache;   // unchanged files are not parsed again for the list

    this(string directory)
    {
        this.directory = directory;
        format = new JsonFormat;
        directory.mkdirRecurse;
    }

    TabSummary[] list()
    {
        TabSummary[] result;
        Cached[string] seen;
        foreach (entry; directory.dirEntries("*.json", SpanMode.shallow))
        {
            immutable id = entry.name.baseName.stripExtension;
            if (!isId(id) || !entry.isFile) continue;
            immutable modified = entry.timeLastModified;
            auto hit = id in cache;
            if (hit && hit.modified == modified) seen[id] = *hit;
            else
            {
                try
                {
                    const tab = format.decode(cast(ubyte[]) readFile(entry.name));
                    seen[id] = Cached(modified, summary(id, tab, modified));
                }
                catch (Exception) continue; // one damaged file must not hide the library
            }
            result ~= seen[id].summary;
        }
        cache = seen;
        return result;
    }

    Tablature load(string id) { return format.decode(cast(ubyte[]) readFile(existing(id))); }

    /// Writes to a temporary file first: a crash never leaves a half-written tab.
    void save(string id, const Tablature tab)
    {
        immutable path = pathOf(id), temporary = path ~ ".tmp";
        writeFile(temporary, format.encode(tab));
        rename(temporary, path);
        immutable modified = path.timeLastModified;
        cache[id] = Cached(modified, summary(id, tab, modified));
    }

    void remove(string id) { removeFile(existing(id)); }

    private static TabSummary summary(string id, const Tablature tab, SysTime modified)
    {
        return TabSummary(id, tab.title, tab.tuning.name, tab.columns.length, modified);
    }

    private string existing(string id)
    {
        immutable path = pathOf(id);
        if (!path.exists) throw new TabNotFoundException;
        return path;
    }

    private string pathOf(string id)
    {
        if (!isId(id)) throw new TabNotFoundException;
        return directory.buildPath(id ~ ".json");
    }

    /// Ids come from URLs: only hexadecimal digits, so no path can leave the directory.
    private static bool isId(string id) { return id.length == 32 && id.all!isHexDigit; }
}
