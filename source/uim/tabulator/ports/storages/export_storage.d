/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.ports.storages.export_storage;

import uim.tabulator.application.dtos.exported_file;

/// Driven port: stores an exported file for the user and returns where it is.
interface ExportStorage
{
    string store(ExportedFile file);
}
