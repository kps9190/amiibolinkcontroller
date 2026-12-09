import SwiftUI

struct DeviceTransferSplash: View, Animatable {
    static let duration = 2.45
    let destination: CGRect?
    var arrival: Double
    @State private var startDate = Date()

    private let designSize: CGFloat = 400
    private let phoneButton = CGPoint(x: 170, y: 190)
    private let phoneFramingScale: CGFloat = 1.62
    private let receiver = CGPoint(x: 465, y: 204)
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
                let artworkSide = min(max(0, size.width - 40), size.height, 430)
                let scale = artworkSide / designSize
                let origin = CGPoint(x: (size.width - artworkSide) / 2, y: (size.height - artworkSide) / 2)
                let panOffset = 265 * pan
                var scene = context
                scene.translateBy(x: origin.x, y: origin.y)
                scene.scaleBy(x: scale, y: scale)
                // Pan right by moving the scene left under the fixed viewport.
                scene.translateBy(x: -panOffset, y: 0)
                scene.opacity = 1 - arrival

                var closeUp = scene
                closeUp.translateBy(x: phoneButton.x, y: phoneButton.y)
                closeUp.scaleBy(x: phoneFramingScale, y: phoneFramingScale)
                closeUp.translateBy(x: -phoneButton.x, y: -phoneButton.y)
                closeUp.opacity *= 1 - eased((pan - 0.66) / 0.30)

                drawPhone(in: closeUp)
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
        polygon([
            CGPoint(x: 69, y: 183.5), CGPoint(x: 265, y: 183.5),
            CGPoint(x: 279, y: 195), CGPoint(x: 57, y: 195)
        ])
    }

    private func drawPhone(in context: GraphicsContext) {
        let front = polygon([
            CGPoint(x: 65, y: 182), CGPoint(x: 269, y: 182),
            CGPoint(x: 285, y: 198), CGPoint(x: 51, y: 198)
        ])
        let side = Path(roundedRect: CGRect(x: 51, y: 195, width: 234, height: 14), cornerRadius: 6)
        context.fill(side, with: .linearGradient(
            Gradient(stops: [
                .init(color: Color(red: 0.93, green: 0.74, blue: 0.53), location: 0),
                .init(color: Color(red: 0.29, green: 0.20, blue: 0.15), location: 0.24),
                .init(color: Color(red: 0.085, green: 0.067, blue: 0.060), location: 0.68),
                .init(color: Color(red: 0.45, green: 0.34, blue: 0.26), location: 1),
            ]), startPoint: CGPoint(x: 169, y: 196), endPoint: CGPoint(x: 169, y: 209)
        ))
        context.fill(front, with: .color(Color(red: 0.11, green: 0.09, blue: 0.10)))
        context.stroke(front, with: .color(Color(red: 0.67, green: 0.50, blue: 0.40)), lineWidth: 1.0)
        context.fill(phoneGlass, with: .linearGradient(
            Gradient(colors: [Color(red: 0.15, green: 0.10, blue: 0.25), Color(red: 0.03, green: 0.05, blue: 0.13)]),
            startPoint: CGPoint(x: 120, y: 181), endPoint: CGPoint(x: 195, y: 198)
        ))

        let sideButton = Path(roundedRect: CGRect(x: 226, y: 199.5, width: 29, height: 2.8), cornerRadius: 1.4)
        context.fill(sideButton, with: .color(Color(red: 0.76, green: 0.59, blue: 0.45)))
    }

    private func drawFinger(in context: GraphicsContext, elapsed: Double) {
        let approach = eased((elapsed - 0.13) / 0.59)
        let retreat = eased((elapsed - 0.79) / 0.43)
        guard approach > 0, retreat < 1 else { return }

        var finger = context
        let travel = 86 * (1 - approach) + 96 * retreat
        let inclination = 38.0
        let angle = inclination * .pi / 180
        finger.translateBy(x: phoneButton.x - travel * cos(angle),
                           y: phoneButton.y - travel * sin(angle))
        finger.rotate(by: .degrees(inclination - 90 - 4 * (1 - approach)))
        finger.opacity *= min(1, approach * 5) * (1 - retreat)
        let contact = max(0, 1 - abs(elapsed - 0.75) / 0.10)
        finger.scaleBy(x: 1 + 0.06 * contact, y: 1 - 0.045 * contact)

        var shape = Path()
        shape.move(to: CGPoint(x: -17, y: -275))
        shape.addCurve(to: CGPoint(x: -11, y: -29),
                       control1: CGPoint(x: -19, y: -152), control2: CGPoint(x: -13, y: -48))
        shape.addCurve(to: CGPoint(x: 0, y: 0),
                       control1: CGPoint(x: -12, y: -11), control2: CGPoint(x: -9, y: 0))
        shape.addCurve(to: CGPoint(x: 13, y: -24),
                       control1: CGPoint(x: 10, y: 1), control2: CGPoint(x: 12, y: -8))
        shape.addCurve(to: CGPoint(x: 16, y: -275),
                       control1: CGPoint(x: 17, y: -79), control2: CGPoint(x: 17, y: -180))
        shape.closeSubpath()

        finger.fill(shape, with: .linearGradient(
            Gradient(stops: [
                .init(color: Color(red: 0.64, green: 0.41, blue: 0.32), location: 0),
                .init(color: Color(red: 0.34, green: 0.19, blue: 0.15), location: 0.46),
                .init(color: Color(red: 0.13, green: 0.08, blue: 0.075), location: 1),
            ]), startPoint: CGPoint(x: -9, y: -4), endPoint: CGPoint(x: 13, y: -119)
        ))
        let nail = Path(roundedRect: CGRect(x: -8, y: -21, width: 12, height: 14), cornerRadius: 5)
        finger.fill(nail, with: .color(Color(red: 0.95, green: 0.70, blue: 0.58).opacity(0.12)))
    }

    private func drawSignal(in context: GraphicsContext, elapsed: Double) {
        let origin = CGPoint(x: 351, y: signalHeight)
        for index in 0..<3 {
            let onset = 0.79 + Double(index) * 0.14
            let reveal = eased((elapsed - onset) / 0.16)
            guard reveal > 0 else { continue }

            var arc = Path()
            arc.addArc(center: origin, radius: 24 + CGFloat(index) * 21,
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

    private func polygon(_ points: [CGPoint]) -> Path {
        Path { path in
            path.addLines(points)
            path.closeSubpath()
        }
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
