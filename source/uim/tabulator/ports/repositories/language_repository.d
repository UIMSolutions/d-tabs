/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.ports.repositories.language_repository;

import uim.tabulator.domain.enumerations.language;

/// Driven port: remembers the language chosen in the desktop window.
interface LanguageRepository
{
    bool load(out Language language);
    void save(Language language);
}
