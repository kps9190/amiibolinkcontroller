import Foundation
import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

nonisolated struct LibraryExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.zip]
    let snapshot: LibraryExportSnapshot

    init(snapshot: LibraryExportSnapshot) {
        self.snapshot = snapshot
    }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnknown)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try makeZIP())
    }

    func makeZIP() throws -> Data {
        // 파일 앱에는 완성된 ZIP 한 개를 전달한다. catalog.json의 경로는 모두 ZIP의 루트 기준이다.
        let archive = try Archive(accessMode: .create)
        try add(snapshot.manifest, at: LibraryArchive.manifestName, to: archive)
        for (filename, data) in snapshot.binaries.sorted(by: { $0.key < $1.key }) {
            try add(data, at: "bins/\(filename)", to: archive)
        }
        for (path, data) in snapshot.photos.sorted(by: { $0.key < $1.key }) {
            try add(data, at: path, to: archive)
        }
        guard let data = archive.data else { throw CocoaError(.fileWriteUnknown) }
        return data
    }

    private func add(_ data: Data, at path: String, to archive: Archive) throws {
        try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(data.count),
                             compressionMethod: .deflate) { offset, size in
            let start = Int(offset)
            return data.subdata(in: start..<(start + size))
        }
    }
}
