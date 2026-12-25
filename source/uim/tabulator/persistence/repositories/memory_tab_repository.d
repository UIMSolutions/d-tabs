/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.repositories.memory_tab_repository;

import std.datetime.systime : Clock, SysTime;
import uim.tabulator.application.dtos.tab_summary;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.persistence.mappers.json_format;
import uim.tabulator.ports.repositories.tab_repository;

/// Library in memory; lost on exit. Stores encoded tabs so that callers never share objects.
final class MemoryTabRepository : TabRepository
{
    private struct Entry { immutable(ubyte)[] data; TabSummary summary; }
    private Entry[string] entries;
    private JsonFormat format;

    this() { format = new JsonFormat; }

    TabSummary[] list()
    {
        TabSummary[] all;
        foreach (e; entries) all ~= e.summary;
        return all;
    }

    Tablature load(string id)
    {
        if (auto e = id in entries) return format.decode(e.data);
        throw new TabNotFoundException;
    }

    void save(string id, const Tablature tab)
    {
        entries[id] = Entry(format.encode(tab),
            TabSummary(id, tab.title, tab.tuning.name, tab.columns.length, Clock.currTime));
    }

    void remove(string id)
    {
        if (!entries.remove(id)) throw new TabNotFoundException;
    }
}
