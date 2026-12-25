/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.ports.usecases.tab_editor;

import uim.tabulator.application.dtos.exported_file;
import uim.tabulator.application.dtos.tab_summary;
import uim.tabulator.domain.entities.tablature;
import uim.tabulator.domain.enumerations.technique;

/// Driving port: everything a user can do with tabs. Violated rules throw DomainException.
interface TabEditorPort
{
    TabSummary[] list();                                    /// newest first
    string create(string title, string tuningName);         /// returns the id
    const(Tablature) open(string id);
    void rename(string id, string title);
    void remove(string id);

    void addNote(string id, size_t stringIndex, int fret, Technique technique);
    void addChord(string id, string spec);                  /// "0 2 2 1 0 0", low -> high, x = muted
    void addRest(string id);
    void addBar(string id);
    void undo(string id);                                   /// removes the last column
    void clear(string id);

    string[] formats();                                     /// file extensions, e.g. "gp4"
    string importFile(string fileName, const(ubyte)[] content);     /// returns the id
    ExportedFile exportFile(string id, string format);
}
