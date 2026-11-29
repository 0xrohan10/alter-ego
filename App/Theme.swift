import SwiftUI

enum Theme {
    static let midnight = Color(red: 16/255, green: 24/255, blue: 43/255)
    static let deep = Color(red: 9/255, green: 13/255, blue: 29/255)
    static let cream = Color(red: 246/255, green: 244/255, blue: 237/255)
    static let ink = Color(red: 20/255, green: 24/255, blue: 34/255)
    static let action = Color(red: 53/255, green: 79/255, blue: 224/255)
    static let brass = Color(red: 214/255, green: 184/255, blue: 125/255)
    static let muted = Color(red: 161/255, green: 179/255, blue: 192/255)
    static let crimson = Color(red: 169/255, green: 45/255, blue: 61/255)
    static let line = Color.white.opacity(0.16)
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 16).frame(minHeight: 52)
            .foregroundStyle(enabled ? Color.white : Theme.cream.opacity(0.35))
            .background(enabled ? Theme.action : Theme.cream.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct NightInputStyle: ViewModifier {
    let focused: Bool
    func body(content: Content) -> some View {
        content
            .tint(Theme.cream)
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.cream.opacity(focused ? 0.8 : 0.3)).frame(height: 2)
            }
    }
}

struct StarryNightBackdrop: View {
    var isPaused = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var frameTime = Date.timeIntervalSinceReferenceDate

    private struct Star {
        let x: Double
        let y: Double
        let radius: Double
        let phase: Double
        let period: Double
        let bright: Bool
    }
    private static let stars: [Star] = {
        var seed: UInt64 = 0xA17E60129
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / 9007199254740992.0
        }
        return (0..<240).map { _ in
            let x = random(), y = random(), brightness = random()
            let radius = brightness > 0.96 ? 1.8 : brightness > 0.75 ? 1.0 : 0.55
            return Star(x: x, y: y, radius: radius, phase: random() * 2 * .pi,
                        period: 2.5 + random() * 5.5, bright: brightness > 0.75)
        }
    }()

    var body: some View {
        ZStack {
            let time = frameTime
            LinearGradient(colors: [Theme.midnight, Theme.deep, Color(red: 3/255, green: 8/255, blue: 17/255)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                drawNebula(in: context, size: size, time: time)
                for star in Self.stars {
                    let x = star.x * size.width
                    let y = star.y * size.height
                    let phase = time * 2 * .pi / star.period + star.phase
                    let wave = 0.5 + 0.4 * sin(phase) + 0.1 * sin(phase * 1.73)
                    let tint = star.bright ? Theme.cream : Color(red: 0.72, green: 0.83, blue: 1)
                    let opacity = star.bright ? 0.28 + 0.72 * wave * wave : 0.16 + 0.35 * wave
                    let point = CGRect(x: x, y: y, width: star.radius * 2, height: star.radius * 2)
                    if star.radius > 1.5 {
                        let center = CGPoint(x: point.midX, y: point.midY)
                        let halo = CGRect(x: center.x - 7, y: center.y - 7, width: 14, height: 14)
                        context.fill(Path(ellipseIn: halo), with: .radialGradient(
                            Gradient(colors: [tint.opacity(opacity * 0.2), .clear]),
                            center: center, startRadius: 0, endRadius: 7))
                    }
                    context.fill(Path(ellipseIn: point), with: .color(tint.opacity(opacity)))
                }
                let interval = 60.0
                let cycle = floor(time / interval)
                let randomDelay = sin(cycle * 93.7) * 24634.6345
                let delay = 10 + 30 * (randomDelay - floor(randomDelay))
                let age = time.truncatingRemainder(dividingBy: interval) - delay
                if age >= 0, age < 1.1 {
                    let progress = age / 1.1
                    let randomX = sin(cycle * 127.1) * 43758.5453
                    let randomY = sin(cycle * 311.7) * 96321.9123
                    let startX = (0.12 + 0.5 * (randomX - floor(randomX))) * size.width
                    let startY = (0.08 + 0.25 * (randomY - floor(randomY))) * size.height
                    let travel = min(360, size.width * 0.3)
                    let head = CGPoint(x: startX + progress * travel, y: startY + progress * travel * 0.45)
                    let tail = CGPoint(x: head.x - 75, y: head.y - 33.75)
                    let opacity = sin(progress * .pi)
                    var trail = Path()
                    trail.move(to: tail); trail.addLine(to: head)
                    context.stroke(trail, with: .linearGradient(
                        Gradient(colors: [.clear, Theme.cream.opacity(opacity)]),
                        startPoint: tail, endPoint: head), lineWidth: 1.5)
                    context.fill(Path(ellipseIn: CGRect(x: head.x - 1, y: head.y - 1, width: 2, height: 2)),
                                 with: .color(Theme.cream.opacity(opacity)))
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: isPaused || scenePhase != .active) {
            guard !isPaused, scenePhase == .active else { return }
            while !Task.isCancelled {
                frameTime = Date.timeIntervalSinceReferenceDate
                do { try await Task.sleep(for: .milliseconds(33)) }
                catch { return }
            }
        }
    }

    private func drawNebula(in context: GraphicsContext, size: CGSize, time: Double) {
        let blue = Color(red: 0.25, green: 0.38, blue: 0.7)
        let violet = Color(red: 0.45, green: 0.25, blue: 0.58)
        let clouds: [(x: Double, y: Double, radius: Double, color: Color)] = [
            (0.08, 0.58, 0.38, blue),
            (0.3, 0.38, 0.31, violet),
            (0.53, 0.31, 0.42, blue),
            (0.7, 0.2, 0.29, violet),
            (0.94, 0.12, 0.36, blue)
        ]
        for (index, cloud) in clouds.enumerated() {
            var layer = context
            layer.translateBy(x: cloud.x * size.width, y: cloud.y * size.height)
            layer.rotate(by: .degrees(-28))
            layer.scaleBy(x: 1.6, y: 0.65)
            let radius = min(size.width, size.height) * cloud.radius
            let opacity = 0.11 + 0.01 * sin(time / 18 + Double(index) * 2.3)
            let gradient = Gradient(stops: [
                .init(color: cloud.color.opacity(opacity), location: 0),
                .init(color: cloud.color.opacity(opacity * 0.55), location: 0.45),
                .init(color: .clear, location: 1)
            ])
            layer.fill(Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)),
                       with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: radius))
        }
    }
}
