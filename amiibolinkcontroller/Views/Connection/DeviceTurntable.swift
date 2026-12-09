import ImageIO
import SwiftUI
import UIKit

/// Rotates one model and changes its finish while the dark side is facing forward.
struct DeviceTurntable: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var startDate = Date()

    private static let frameCount = 96
    private static let sideProfileFrame = 72.0
    private let rotationDuration = 4.8

    enum Finish: CaseIterable {
        case black, gray, pink, lime, yellow, skyBlue, pattern

        var tint: Color? {
            switch self {
            case .black, .pattern: nil
            case .gray: Color(red: 0.66, green: 0.69, blue: 0.72)
            case .pink: Color(red: 0.98, green: 0.50, blue: 0.69)
            case .lime: Color(red: 0.64, green: 0.85, blue: 0.15)
            case .yellow: Color(red: 1, green: 0.78, blue: 0.17)
            case .skyBlue: Color(red: 0.26, green: 0.69, blue: 0.95)
            }
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion || scenePhase != .active)) { timeline in
            Canvas { context, size in
                let elapsed = reduceMotion ? 0 : max(0, timeline.date.timeIntervalSince(startDate))
                let rotations = elapsed / rotationDuration
                let turn = Int(rotations)
                let framePosition = (rotations - Double(turn)) * Double(Self.frameCount)
                let frame = Int(framePosition)
                let finishes = Finish.allCases
                let current = finishes[turn % finishes.count]
                let next = finishes[(turn + 1) % finishes.count]
                let rect = CGRect(origin: .zero, size: size)

                // Blend only across the two frames bracketing the edge-on view.
                let finishMix = min(1, max(0, (framePosition - Self.sideProfileFrame + 1) / 2))
                Self.draw(in: context, rect: rect, frame: frame, finish: finishMix == 1 ? next : current)
                if finishMix > 0, finishMix < 1 {
                    var nextFinish = context
                    nextFinish.opacity = finishMix
                    Self.draw(in: nextFinish, rect: rect, frame: frame, finish: next)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func draw(in context: GraphicsContext, rect: CGRect, frame: Int = 0, finish: Finish = .black) {
        let variant = finish == .pattern ? "pattern" : "black"
        guard let image = TurntableFrames.image(at: frame, variant: variant) else {
            context.draw(context.resolve(Image(.amiloop)), in: rect)
            return
        }
        let crop = TurntableFrames.crop
        let fitted = CGRect(
            x: rect.minX + crop.minX * rect.width,
            y: rect.minY + crop.minY * rect.height,
            width: crop.width * rect.width,
            height: crop.height * rect.height
        )
        context.draw(context.resolve(Image(uiImage: image)), in: fitted)

        if let tint = finish.tint, let mask = TurntableFrames.image(at: frame, variant: "mask") {
            var coating = context
            coating.clipToLayer { layer in
                layer.draw(layer.resolve(Image(uiImage: mask)), in: fitted)
            }
            coating.blendMode = .screen
            coating.fill(Path(fitted), with: .color(tint))
        }
    }
}

private enum TurntableFrames {
    // The renders use an 896 px square camera frame. Store only its occupied central region.
    static let crop = CGRect(x: 208.0 / 896, y: 72.0 / 896, width: 480.0 / 896, height: 752.0 / 896)

    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    static func image(at frame: Int, variant: String) -> UIImage? {
        let filename = String(format: "Device-%@-%02d", variant, frame)
        let key = filename as NSString
        if let image = cache.object(forKey: key) { return image }

        let url = Bundle.main.url(forResource: filename, withExtension: "webp", subdirectory: "Turntable")
            ?? Bundle.main.url(forResource: filename, withExtension: "webp")
        guard let url, let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let bitmap = CGImageSourceCreateImageAtIndex(source, 0, options) else { return nil }
        let displayImage = UIImage(cgImage: bitmap)
        cache.setObject(displayImage, forKey: key, cost: bitmap.bytesPerRow * bitmap.height)
        return displayImage
    }
}
