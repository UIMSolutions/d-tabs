/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.mappers.json_format;

import std.algorithm : map;
import std.array : array;
import std.conv : ConvException, to;
import std.json : JSONException, JSONValue, parseJSON;
import std.string : representation;
import std.utf : UTFException, validate;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;
import uim.tabulator.domain.exceptions.domain_exception;
import uim.tabulator.domain.types.tab_column;
import uim.tabulator.domain.types.tuning;
import uim.tabulator.ports.services.tab_format;

/// The program's own format, version 2:
/// {"version":2,"title","tuning","strings":[...],"columns":[{"bar":true} | {"frets":[...],"techniques":[...]}]}
/// Version 1 stored a column as a plain array of frets; it can still be read.
final class JsonFormat : TabFormat
{
    string extension() const { return "json"; }

    immutable(ubyte)[] encode(const Tablature tab)
    {
        JSONValue[] columns;
        foreach (ref c; tab.columns)
            columns ~= c.isBar
                ? JSONValue(["bar": true])
                : JSONValue(["frets": JSONValue(c.notes.map!(n => n.fret).array),
                             "techniques": JSONValue(c.notes.map!(n => n.technique.to!string).array)]);
        auto j = JSONValue(["title": tab.title, "tuning": tab.tuning.name]);
        j["version"] = 2;
        j["strings"] = tab.tuning.strings;
        j["columns"] = columns;
        return j.toString().representation;
    }

    Tablature decode(const(ubyte)[] data)
    {
        try return read(cast(const(char)[]) data);
        catch (JSONException e) throw new DomainException("error.fileContent");
        catch (ConvException e) throw new DomainException("error.fileContent");
        catch (UTFException e) throw new DomainException("error.fileContent");
    }

    private static Tablature read(const(char)[] text)
    {
        validate(text);
        auto j = parseJSON(text);
        auto strings = j["strings"].array.map!(s => s.str).array;
        auto tab = new Tablature(j["title"].str, Tuning(j["tuning"].str, strings.idup));
        foreach (c; j["columns"].array)
        {
            if (c.type == typeof(c.type).array) // version 1
                tab.addColumn(c.array.map!(f => f.integer.to!int).array);
            else if (auto bar = "bar" in c.object)
            {
                if (bar.boolean) tab.addBar();
            }
            else
            {
                auto notes = c["frets"].array.map!(f => Note(f.integer.to!int)).array;
                auto techniques = c["techniques"].array;
                if (techniques.length != notes.length) throw new DomainException("error.fileContent");
                foreach (i, t; techniques) notes[i].technique = t.str.to!Technique;
                tab.addNotes(notes);
            }
        }
        return tab;
    }
}
