/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.application.dtos.tab_summary;

import std.datetime.systime : SysTime;

/// Entry in the tab library.
struct TabSummary
{
    string id, title, tuning;
    size_t columns;
    SysTime modified;
}
