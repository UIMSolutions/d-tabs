/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.ports.repositories.tab_repository;

import uim.tabulator.application.dtos.tab_summary;
import uim.tabulator.domain.entities.tablature;

/// Driven port: the tab library. Unknown ids throw TabNotFoundException.
interface TabRepository
{
    TabSummary[] list();
    Tablature load(string id);
    void save(string id, const Tablature tab);
    void remove(string id);
}
