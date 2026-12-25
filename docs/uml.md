# UML

## Components
```mermaid
flowchart LR
  Browser["Browser / webview"] -->|HTTP, htmx| Web[presentation.web]
  CLI[presentation.cli] --> T([TranslatorPort])
  Web --> E([TabEditorPort])
  Web --> T
  Web -->|desktop| X([ExportStorage])
  Web -->|desktop| LR([LanguageRepository])
  E -.-> UC[EditTabs]
  T -.-> TS[TranslationService]
  UC --> D[domain.Tablature]
  UC --> R([TabRepository])
  UC --> F([TabFormat])
  TS --> TR([TranslationRepository])
  R -.-> FR[FileTabRepository]
  R -.-> MR[MemoryTabRepository]
  F -.-> J[JsonFormat]
  F -.-> TX[TextFormat]
  F -.-> G[Gp4Format]
  X -.-> FS[FolderExportStorage]
  LR -.-> FL[FileLanguageRepository]
  TR -.-> ET[EmbeddedTranslationRepository]
  TR -.-> FT[FileTranslationRepository]
```
Solid: uses. Dashed: is implemented by.

## Domain
```mermaid
classDiagram
  Tablature *-- Tuning
  Tablature *-- "0..20000" TabColumn
  TabColumn *-- "0..12" Note
  Note --> Technique
  Tablature ..> DomainException
  DomainException <|-- TabNotFoundException
  class Tablature { title rename() addColumn() addNotes() addNote() addRest() addBar() removeLast() clear() }
  class TabColumn { notes isBar }
  class Note { fret technique }
  class DomainException { key args }
```

## Adding a note
```mermaid
sequenceDiagram
  participant B as Browser
  participant W as WebServer
  participant U as EditTabs
  participant R as TabRepository
  participant T as Tablature
  B->>W: POST /tabs/{id}/notes (htmx)
  W->>U: addNote(id, string, fret, technique)
  U->>R: load(id)
  U->>T: addNote(...)
  alt rule violated
    T-->>W: DomainException(key, args)
    W-->>B: 422, sheet with translated message
  else
    U->>R: save(id, tab)
    W-->>B: 200, new sheet
  end
```
