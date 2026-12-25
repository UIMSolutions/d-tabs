/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.ports.repositories.translation_repository;

import uim.tabulator.domain.enumerations.language;

/// Driven port: source of translations (key -> text).
interface TranslationRepository
{
    /// Empty if the source does not contain this language.
    string[string] load(Language language);
}
