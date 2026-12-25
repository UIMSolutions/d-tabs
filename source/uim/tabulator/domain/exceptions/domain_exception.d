/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.exceptions.domain_exception;

/// Violated business rule. Carries a translation key ("error.*") and its arguments, no
/// finished text: the presentation layer decides on the language.
class DomainException : Exception
{
    string key;
    string[] args;

    this(string key, string[] args = null, string file = __FILE__, size_t line = __LINE__) pure @safe
    {
        super(key, file, line);
        this.key = key;
        this.args = args;
    }
}

final class TabNotFoundException : DomainException
{
    this(string file = __FILE__, size_t line = __LINE__) pure @safe
    {
        super("error.tabNotFound", null, file, line);
    }
}
