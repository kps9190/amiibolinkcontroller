import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated enum LibraryPhoto {
    /// 보관함에 저장할 사진만 JPEG로 만든다. 목록에서 볼 때는 저장 파일을 다시 압축하지 않는다.
    @concurrent static func thumbnail(from data: Data) async throws -> Data {
        let image = try await preview(from: data, maxPixelSize: 720)
        try Task.checkCancellation()
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }

        CGImageDestinationAddImage(destination, image,
                                   [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        return output as Data
    }

    /// 원본 전체를 펼치지 않고 표시할 픽셀 수만큼만 디코딩한다. 촬영 방향은 이때 한 번 반영한다.
    @concurrent static func preview(from data: Data, maxPixelSize: Int) async throws -> CGImage {
        try Task.checkCancellation()
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw CocoaError(.fileReadCorruptFile) }
        return image
    }
}
