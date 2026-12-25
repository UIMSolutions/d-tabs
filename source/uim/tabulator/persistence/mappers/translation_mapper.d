/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.mappers.translation_mapper;

import std.json : parseJSON;

/// Converts a flat JSON object into a table key -> text.
string[string] toCatalog(string json)
{
    string[string] result;
    foreach (key, value; parseJSON(json).object) result[key] = value.str;
    return result;
}
