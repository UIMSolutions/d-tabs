/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.ports.services.translator;

import uim.tabulator.domain.enumerations.language;

/// Driving port: texts in the requested language.
interface TranslatorPort
{
    /// Text for the key; falls back to English, then to the key itself.
    /// "%1", "%2", ... are replaced by `args`.
    string text(Language language, string key, const(string)[] args = null) const @safe;

    /// Best supported language for an Accept-Language header, otherwise `fallback`.
    Language negotiate(string acceptLanguage, Language fallback) const @safe;
}
