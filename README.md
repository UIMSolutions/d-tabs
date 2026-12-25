# D-Tabs

Guitar tablature editor in D. vibe.d serves the interface (tabler.io, htmx); it runs as a **server** for the
browser or as a **desktop** program in a webview window, also as a Flatpak.

Author: Ozan Nurettin Süel · © 2026 Ozan Nurettin Süel · Licence: Apache 2.0 (see [LICENSE](LICENSE))

## Features
- Notes, chords, rests and bar lines; hammer-on, pull-off, slide, bend, vibrato
- Tunings Standard, Drop D, DADGAD, Open G; other tunings through import
- Tab library, every change is saved at once
- Import and export: JSON, text, Guitar Pro 4
- Help and info in the interface; German, English, Japanese, French, Spanish, Turkish
- No internet needed: tabler.io and htmx are embedded in the binary

## Requirements
- dub and dmd or ldc
- only for desktop mode: [libwebview](https://github.com/webview/webview) with WebKitGTK

## Running
    dub run                       # desktop mode: own window (webview)
    dub run -- --mode=server      # server mode: open http://127.0.0.1:8766 in the browser
    dub run -c headless           # server mode only, builds without libwebview
    dub run -- --lang=ja          # choose the language
    dub run -- --help             # all options

| | Server | Desktop |
|---|---|---|
| Interface | any browser | own window |
| Address | `bindAddress`:`port` | 127.0.0.1, any free port |
| Exports | browser download | Downloads folder |
| Language choice | cookie per browser | saved in the library folder |

Flatpak: [flatpak/README.md](flatpak/README.md).

## Configuration
`config/default.json`, overridden by environment variables, these by the command line.

| Key | Environment variable | Default |
|---|---|---|
| `mode` | `DTABS_MODE` | `auto` (`desktop` if built in, otherwise `server`) |
| `bindAddress` | `DTABS_BIND_ADDRESS` | `127.0.0.1` |
| `port` | `DTABS_PORT` | 8766 |
| `language` | `DTABS_LANGUAGE` | `auto` (language of the browser) |
| `storage` | `DTABS_STORAGE` | `file`; `memory` keeps nothing after exit |
| `dataDir` | `DTABS_DATA_DIR` | empty = `~/.local/share/d-tabs/library` |
| `exportDir` | `DTABS_EXPORT_DIR` | empty = Downloads folder (desktop mode) |
| `translationsDir` | `DTABS_TRANSLATIONS_DIR` | `data/i18n` |
| `tlsCertificate`, `tlsKey` | `DTABS_TLS_CERTIFICATE`, `DTABS_TLS_KEY` | empty; both set (PEM) = HTTPS |

### Security in server mode
There is no login. By default the server only listens on 127.0.0.1. With `--bind=0.0.0.0` everyone in the network
can read, change and delete all tabs; put a reverse proxy with authentication in front of it. Requests from
foreign web pages are rejected (Origin check), on 127.0.0.1 also foreign host names (DNS rebinding).

## File formats
| Format | Import | Export | Lost |
|---|---|---|---|
| JSON (version 2, reads version 1) | yes | yes | nothing |
| Text | yes, also hand-written tabs | yes | rests, a bar line at the very end |
| Guitar Pro 4 | first track with 4–7 strings | yes, up to 7 strings | rhythm, dynamics, further tracks |

JSON files of the earlier program ("tabulator") are opened with "Import a file".

## Translations
The texts are in `data/i18n/<code>.json` and are embedded. If the folder is in the working directory at start, its
files take precedence, so changes need only a restart. New language: add a file and extend `Language` in
`source/uim/tabulator/domain/enumerations/language.d`; the tests check that all keys are present.

## Architecture
Hexagonal under `source/uim/tabulator/`; dependencies point inwards.

| Layer | Content |
|---|---|
| `domain` | `Tablature` with its rules, notes, tunings, techniques, ASCII layout, languages |
| `ports` | `TabEditorPort`, translator, file formats, repositories, export storage |
| `application` | use case `EditTabs`, `TranslationService`, `AppInfo` |
| `infrastructure` | configuration |
| `persistence` | libraries (files, memory), formats (JSON, text, GP4), translations, export folder |
| `presentation` | `cli`, `web` (vibe.d, Diet, htmx), `webview` |

`source/app.d` wires everything. Diagrams: [docs/uml.md](docs/uml.md), NAF: [docs/naf.md](docs/naf.md).

## Tests
    dub test -c headless
    dub build -c headless && tests/smoke.sh ./d-tabs

## legacy/
`original-2026-12-25.tar.gz` contains the sources before the conversion (dgui and GTK interface).
