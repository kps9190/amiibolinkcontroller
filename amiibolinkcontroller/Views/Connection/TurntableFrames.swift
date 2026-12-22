import ImageIO
import UIKit

/// 애니메이션과 스플래시가 같은 프레임을 사용하며, 디코딩된 이미지에만 캐시 비용을 부과한다.
enum TurntableFrames {
    static let frameCount = 96
    enum Variant: String, CaseIterable { case black, pattern, mask }

    // 896픽셀 정사각형 렌더에서 기기가 차지하는 중앙 영역만 저장한다. 그릴 때는 원래 위치와 비율을 복원한다.
    static let crop = CGRect(x: 208.0 / 896, y: 72.0 / 896, width: 480.0 / 896, height: 752.0 / 896)

    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    // Xcode가 리소스를 번들 루트로 복사하는 구성과 하위 폴더를 보존하는 구성을 모두 지원한다.
    private static let directory = Bundle.main.url(
        forResource: "Device-black-00", withExtension: "webp", subdirectory: "Turntable"
    )?.deletingLastPathComponent() ?? Bundle.main.resourceURL

    static func image(at frame: Int, variant: Variant) -> UIImage? {
        let filename = String(format: "Device-%@-%02d", variant.rawValue, frame)
        let key = filename as NSString
        if let image = cache.object(forKey: key) { return image }

        guard let url = directory?.appending(path: filename + ".webp"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let bitmap = CGImageSourceCreateImageAtIndex(source, 0, options) else { return nil }
        let displayImage = UIImage(cgImage: bitmap)
        cache.setObject(displayImage, forKey: key, cost: bitmap.bytesPerRow * bitmap.height)
        return displayImage
    }
}
