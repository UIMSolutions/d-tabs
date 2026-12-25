/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.application.dtos.app_info;

/// Name, version, author and licence; the only source for interface and command line.
struct AppInfo
{
    enum name       = "D-Tabs";
    enum appVersion = "1.0.0";
    enum author     = "Ozan Nurettin Süel";
    enum copyright  = "© 2026 Ozan Nurettin Süel";
    enum license    = "Apache-2.0";
    enum thirdParty = "vibe.d (MIT) · Tabler 1.0.0 (MIT) · htmx 2.0.4 (0BSD) · webview (MIT)";
}
