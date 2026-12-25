/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.types.tab_column;

import uim.tabulator.domain.enumerations.technique;

struct Note
{
    enum noFret = -1;

    int fret = noFret;      /// noFret = string not played
    Technique technique;

    bool played() const pure nothrow @nogc @safe { return fret >= 0; }
}

/// One moment in the tab: a note per string (all silent = rest) or a bar line.
struct TabColumn
{
    Note[] notes;
    bool isBar;
}
