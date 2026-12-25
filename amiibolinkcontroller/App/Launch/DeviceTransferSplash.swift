import SwiftUI

/// 경과 시간은 터치·신호 연출에, arrival은 연결 화면으로 합류하는 마지막 구간에만 쓴다.
/// 실제 기기 연결 여부와 독립적으로 재생한다.
struct DeviceTransferSplash: View, Animatable {
    static let duration = 2.45
    let destination: CGRect?
    var arrival: Double
    @State private var startDate = Date()

    private let designSize: CGFloat = 400
    private let phoneButton = CGPoint(x: 170, y: 190)
    private let phoneFramingScale: CGFloat = 1.62
    private let receiver = CGPoint(x: 507, y: 204)
    private let signalHeight: CGFloat = 192

    var animatableData: Double {
        get { arrival }
        set { arrival = newValue }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            Canvas { context, size in
                let elapsed = max(0, timeline.date.timeIntervalSince(startDate))
                let pan = eased((elapsed - 0.93) / 0.94)
                // 접힘 방향과 관계없이 전체 화면 중앙에서 재생하고, 마지막에만 연결 화면의 기기 위치로 이동한다.
                let artworkSide = min(max(0, size.width - 40), size.height, 430)
                let scale = artworkSide / designSize
                let origin = CGPoint(x: (size.width - artworkSide) / 2, y: (size.height - artworkSide) / 2)
                let panOffset = (receiver.x - designSize / 2) * pan
                var scene = context
                scene.translateBy(x: origin.x, y: origin.y)
                scene.scaleBy(x: scale, y: scale)
                // 화면을 고정하고 장면을 왼쪽으로 움직이면 시점이 오른쪽의 수신 기기로 이동한다.
                scene.translateBy(x: -panOffset, y: 0)
                scene.opacity = 1 - arrival

                var closeUp = scene
                closeUp.translateBy(x: phoneButton.x, y: phoneButton.y)
                closeUp.scaleBy(x: phoneFramingScale, y: phoneFramingScale)
                closeUp.translateBy(x: -phoneButton.x, y: -phoneButton.y)
                closeUp.opacity *= 1 - eased((pan - 0.66) / 0.30)

                closeUp.draw(closeUp.resolve(Image(.splashPhoneRail)),
                             in: CGRect(x: 53, y: 180, width: 234, height: 28))
                var reflection = closeUp
                reflection.clip(to: phoneGlass)
                reflection.translateBy(x: 0, y: 2 * phoneButton.y)
                reflection.scaleBy(x: 1, y: -1)
                reflection.opacity *= 0.17 * (1 - pan)
                drawFinger(in: reflection, elapsed: elapsed)
                drawFinger(in: closeUp, elapsed: elapsed)
                let deviceStart = CGRect(
                    x: origin.x + (receiver.x - 120 - panOffset) * scale,
                    y: origin.y + (receiver.y - 120) * scale,
                    width: 240 * scale, height: 240 * scale
                )
                var receivingDevice = context
                receivingDevice.opacity = eased(pan / 0.12)
                DeviceTurntable.draw(in: receivingDevice, rect: arrivalFrame(from: deviceStart))
                drawSignal(in: scene, elapsed: elapsed)
                drawReception(in: scene, elapsed: elapsed)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(1 - arrival).ignoresSafeArea())
        .accessibilityHidden(true)
    }

    private func arrivalFrame(from source: CGRect) -> CGRect {
        guard let destination else { return source }
        return CGRect(
            x: source.minX + (destination.minX - source.minX) * arrival,
            y: source.minY + (destination.minY - source.minY) * arrival,
            width: source.width + (destination.width - source.width) * arrival,
            height: source.height + (destination.height - source.height) * arrival
        )
    }

    private var phoneGlass: Path {
        Path(roundedRect: CGRect(x: 57, y: 181, width: 226, height: 17), cornerRadius: 7)
    }

    private func drawFinger(in context: GraphicsContext, elapsed: Double) {
        let approach = eased((elapsed - 0.32) / 0.38)
        let retreat = eased((elapsed - 0.78) / 0.20)
        guard approach > 0, retreat < 1 else { return }

        var finger = context
        let remaining = 1 - approach
        finger.translateBy(x: phoneButton.x - 22 * remaining - 25 * retreat,
                           y: phoneButton.y - 17 * remaining - 13 * retreat)
        finger.opacity *= 0.79 * min(1, approach * 3) * (1 - retreat)

        // 손가락 끝의 가장 낮은 점을 기준으로 잡아 화면을 누를 때 접촉 위치가 움직이지 않게 한다.
        let contact = eased((elapsed - 0.70) / 0.055) * (1 - retreat)
        finger.scaleBy(x: 1 + 0.025 * contact, y: 1 - 0.045 * contact)
        let frame = CGRect(x: -60.8, y: -34.4, width: 75, height: 37.5)
        finger.clipToLayer { mask in
            mask.fill(Path(frame), with: .linearGradient(
                Gradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white.opacity(0.45), location: 0.30),
                    .init(color: .white, location: 0.68)
                ]),
                startPoint: CGPoint(x: frame.minX, y: .zero),
                endPoint: CGPoint(x: frame.maxX, y: .zero)
            ))
        }
        finger.draw(finger.resolve(Image(.splashFingerPhoto)), in: frame)
    }

    private func drawSignal(in context: GraphicsContext, elapsed: Double) {
        let origin = CGPoint(x: 361, y: signalHeight)
        for index in 0..<3 {
            let onset = 0.79 + Double(index) * 0.14
            let reveal = eased((elapsed - onset) / 0.16)
            guard reveal > 0 else { continue }

            var arc = Path()
            arc.addArc(center: origin, radius: 26 + CGFloat(index) * 20,
                       startAngle: .degrees(-46 * reveal), endAngle: .degrees(46 * reveal), clockwise: false)
            let fade = 1 - eased((elapsed - 1.29 - Double(index) * 0.05) / 0.32)
            context.stroke(arc, with: .color(.blue.opacity(reveal * fade)),
                           style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
    }

    private func drawReception(in context: GraphicsContext, elapsed: Double) {
        guard elapsed >= 1.78 else { return }
        let center = CGPoint(x: receiver.x, y: signalHeight)
        let progress = clamped((elapsed - 1.78) / 0.53)
        let intensity = 1 - progress
        let ring = circle(at: center, radius: 8 + 45 * progress)
        context.stroke(ring, with: .color(.cyan.opacity(intensity)), lineWidth: 3.2)
    }

    private func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                               width: 2 * radius, height: 2 * radius))
    }

    private func clamped(_ fraction: Double) -> Double {
        min(1, max(0, fraction))
    }

    private func eased(_ fraction: Double) -> Double {
        let value = clamped(fraction)
        return value * value * (3 - 2 * value)
    }
}
