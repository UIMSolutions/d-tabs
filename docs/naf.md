# NAF v4 description

| View | Content |
|---|---|
| C1 Capabilities | Write, manage, import and export guitar tablature; use in six languages; operation without internet |
| C2 Enterprise vision | One editor for a single desktop user or, as a server, for several browsers |
| S1 Services | Library (`/`), editor (`/tabs/{id}`), import (`/import`), export, help (`/help`), info (`/about`) |
| S3 Interfaces | HTTP(S) with HTML pages and htmx fragments; command line; files (JSON, text, GP4) |
| L1 Nodes | Browser or webview, application, file system |
| L4 Activities | Input, load tab, check rules, save, render |
| L7 Information | Tablature, column, note, tuning, technique, translations, configuration |
| P1 Resources | D, vibe.d 0.10.7, tabler.io 1.0.0, htmx 2.0.4, libwebview 0.12 (desktop) |
| P2 Structure | One process. Server mode: event loop on the main thread. Desktop mode: server thread, window on the main thread |
| A1 Metadata | Version 1.0.0, author Ozan Nurettin Süel, © 2026, licence Apache 2.0 |

## HTTP interface
Forms are sent as `application/x-www-form-urlencoded`. With the header `HX-Request: true` the server answers with
the changed fragment, otherwise with a page or a redirect (303).

| Request | Fields | Effect |
|---|---|---|
| `POST /tabs` | `title`, `tuning` | new tab |
| `POST /import` | `file` (multipart, up to 4 MB) | new tab from a file |
| `GET /tabs/{id}` | – | editor |
| `POST /tabs/{id}/title` | `title` | rename |
| `POST /tabs/{id}/notes` | `string` (0 = lowest), `fret` (0–24), `technique` | add a note |
| `POST /tabs/{id}/chords` | `chord`, e.g. `x 3 2 0 1 0` | add a chord |
| `POST /tabs/{id}/rests`, `bars` | – | add a rest or bar line |
| `POST /tabs/{id}/undo`, `clear`, `delete` | – | remove the last column, all columns, the tab |
| `GET /tabs/{id}/export/{json,txt,gp4}` | – | download |
| `POST /tabs/{id}/export/{json,txt,gp4}` | – | desktop mode: save in the export folder |

Status codes: 403 foreign origin or host, 404 unknown tab or page, 422 violated rule or unreadable file.
