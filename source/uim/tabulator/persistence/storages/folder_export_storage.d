/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.storages.folder_export_storage;

import std.conv : to;
import std.file : exists, mkdirRecurse, write;
import std.path : buildPath, extension, stripExtension;
import uim.tabulator.application.dtos.exported_file;
import uim.tabulator.ports.storages.export_storage;

/// Stores exports in a folder (desktop: Downloads). Existing files are kept: "Song (1).gp4".
final class FolderExportStorage : ExportStorage
{
    private string directory;

    this(string directory) { this.directory = directory; }

    string store(ExportedFile file)
    {
        directory.mkdirRecurse;
        string path = directory.buildPath(file.name);
        for (int n = 1; path.exists; ++n)
            path = directory.buildPath(file.name.stripExtension ~ " (" ~ n.to!string ~ ")" ~ file.name.extension);
        path.write(file.content);
        return path;
    }
}
