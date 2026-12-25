/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.ports.services.tab_format;

import uim.tabulator.domain.entities.tablature;

/// Driven port: a file format for import and export.
interface TabFormat
{
    string extension() const;       /// without dot, lower case
    immutable(ubyte)[] encode(const Tablature tab);
    Tablature decode(const(ubyte)[] data);
}
