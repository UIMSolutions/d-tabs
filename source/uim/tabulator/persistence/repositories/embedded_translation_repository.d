/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.persistence.repositories.embedded_translation_repository;

import uim.tabulator.domain.enumerations.language;
import uim.tabulator.persistence.mappers.translation_mapper;
import uim.tabulator.ports.repositories.translation_repository;

/// Translations from data/i18n, embedded into the binary at compile time.
final class EmbeddedTranslationRepository : TranslationRepository
{
    string[string] load(Language language)
    {
        final switch (language)
        {
            static foreach (member; __traits(allMembers, Language))
            {
                case __traits(getMember, Language, member):
                    return toCatalog(import("i18n/" ~ __traits(getMember, Language, member) ~ ".json"));
            }
        }
    }
}
