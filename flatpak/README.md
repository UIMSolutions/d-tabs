# D-Tabs as a Flatpak

App ID: `io.github.UIMSolutions.d_tabs` · Runtime: GNOME 51 · Compiler: ldc (SDK extension 26.08)

| File | Purpose |
|---|---|
| `io.github.UIMSolutions.d_tabs.yml` | manifest: builds libwebview and the `desktop` configuration |
| `dub-sources.json` | dub dependencies as offline sources (generated) |
| `generate-dub-sources.py` | creates `dub-sources.json` from `../dub.selections.json` |
| `*.desktop`, `*.metainfo.xml`, `*.svg` | menu entry, AppStream metadata, icon |

Run all commands in the project directory.

## Once: runtime, SDK and compiler
```bash
flatpak install --user flathub org.gnome.Sdk//51 org.gnome.Platform//51 \
    org.freedesktop.Sdk.Extension.ldc//26.08 org.freedesktop.Sdk.Extension.llvm22//26.08
```

## Build and install
```bash
flatpak-builder --user --install --force-clean build-dir flatpak/io.github.UIMSolutions.d_tabs.yml
flatpak run io.github.UIMSolutions.d_tabs
```

## Pass on as a single file
```bash
flatpak-builder --user --force-clean --repo=repo build-dir flatpak/io.github.UIMSolutions.d_tabs.yml
flatpak build-bundle repo D-Tabs.flatpak io.github.UIMSolutions.d_tabs \
    --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo

# on the target computer
flatpak install --user D-Tabs.flatpak
```

## New version
1. Increase `appVersion` in `source/uim/tabulator/application/dtos/app_info.d`.
2. Add a `<release>` entry to the `metainfo.xml`.
3. If `dub.selections.json` changed: `./flatpak/generate-dub-sources.py`.

## Sandbox
- Tabs are stored in `~/.var/app/io.github.UIMSolutions.d_tabs/data/d-tabs/library`.
- Exports go to Downloads, the only folder with direct access. Imports use the file chooser portal.
- No network permission: the server listens inside the sandbox's own network namespace, so `--mode=server`
  cannot be reached from outside. Use the normal build for server mode.
- `GIO_USE_PROXY_RESOLVER=dummy` and `GIO_USE_NETWORK_MONITOR=base` are needed because WebKit does not load the
  page without network permission otherwise.
