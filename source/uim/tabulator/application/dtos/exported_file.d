/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.application.dtos.exported_file;

struct ExportedFile
{
    string name;                /// suggested file name with extension
    immutable(ubyte)[] content;
}
