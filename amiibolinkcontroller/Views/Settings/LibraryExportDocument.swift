import Foundation
import SwiftUI
import UniformTypeIdentifiers

nonisolated struct LibraryExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.folder]
    let snapshot: LibraryExportSnapshot

    init(snapshot: LibraryExportSnapshot) {
        self.snapshot = snapshot
    }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnknown)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        makeFolder()
    }

    func makeFolder() -> FileWrapper {
        var files = ["data.json": FileWrapper(regularFileWithContents: snapshot.manifest)]
        if !snapshot.binaries.isEmpty {
            files["bins"] = FileWrapper(directoryWithFileWrappers: snapshot.binaries.mapValues {
                FileWrapper(regularFileWithContents: $0)
            })
        }
        return FileWrapper(directoryWithFileWrappers: files)
    }
}
