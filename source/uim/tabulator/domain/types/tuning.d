/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.types.tuning;

/// Strings ordered low -> high (index 0 = lowest string).
/// An empty name marks a custom tuning, e.g. from an imported file.
struct Tuning
{
    string name;
    immutable(string)[] strings;
}

immutable Tuning[] tuningCatalog = [
    Tuning("Standard", ["E", "A", "D", "G", "B", "e"]),
    Tuning("Drop D",   ["D", "A", "D", "G", "B", "e"]),
    Tuning("DADGAD",   ["D", "A", "D", "G", "A", "D"]),
    Tuning("Open G",   ["D", "G", "D", "G", "B", "D"]),
];
