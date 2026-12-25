import SwiftUI

/// 기기를 세운 채 회전시키고, 검은 옆면이 카메라를 향할 때 색상을 바꾼다.
/// 프레임과 색상은 같은 경과 시간에서 계산한다. 화면 갱신이 건너뛰어도 두 값이 어긋나지 않는다.
/// 렌더 프레임 수나 시작 각도를 바꿀 때는 옆면 위치인 sideProfileFrame도 함께 맞춘다.
struct DeviceTurntable: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var startDate = Date()

    private static let frameCount = TurntableFrames.frameCount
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

                // 옆면이 보이는 두 프레임 사이에서만 색상을 섞어 정면에서 바뀌는 것처럼 보이지 않게 한다.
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
        let variant: TurntableFrames.Variant = finish == .pattern ? .pattern : .black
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

        if let tint = finish.tint, let mask = TurntableFrames.image(at: frame, variant: .mask) {
            var coating = context
            coating.clipToLayer { layer in
                layer.draw(layer.resolve(Image(uiImage: mask)), in: fitted)
            }
            coating.blendMode = .screen
            coating.fill(Path(fitted), with: .color(tint))
        }
    }
}
