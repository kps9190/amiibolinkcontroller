import Foundation
import Testing
import UIKit
@testable import amiibolinkcontroller

struct LibraryResourceTests {
    @MainActor
    @Test func binAcceptsExactLimitAndRejectsOneExtraByte() throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".bin")
        defer { try? FileManager.default.removeItem(at: url) }
        let bytes = Data(repeating: 0x52, count: 64 * 1024)
        try bytes.write(to: url)
        let file = try AmiiboTagFile.readBinary(from: url)
        #expect(file.data == bytes)

        try (bytes + Data([1])).write(to: url)
        #expect(throws: AmiiboTagFile.BinaryError.tooLarge) {
            _ = try AmiiboTagFile.readBinary(from: url)
        }
    }

    @MainActor
    @Test func previewUsesDisplayPixelsAndKeepsTheStoredPhotoLarger() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 600), format: format)
        let data = renderer.pngData { context in
            context.fill(CGRect(x: 0, y: 0, width: 1200, height: 600))
        }
        let stored = try await LibraryPhoto.thumbnail(from: data)
        let original = try #require(UIImage(data: stored)?.cgImage)
        #expect(original.width == 720)
        #expect(original.height == 360)
        let preview = try await LibraryPhoto.preview(from: stored, maxPixelSize: 144)
        #expect(preview.width == 144)
        #expect(preview.height == 72)
    }
}
