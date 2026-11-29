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
            .foregroundStyle(enabled ? Color.white : Theme.ink.opacity(0.4))
            .background(enabled ? Theme.action : Theme.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct PaperInputStyle: ViewModifier {
    let focused: Bool
    func body(content: Content) -> some View {
        content
            .tint(Theme.action)
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .overlay(alignment: .bottom) {
                Rectangle().fill(focused ? Theme.action : Theme.ink.opacity(0.3)).frame(height: 2)
            }
    }
}

struct StarryNightBackdrop: View {
    var isPaused = false
    @Environment(\.scenePhase) private var scenePhase

    private struct Star {
        let x: Double
        let y: Double
        let radius: Double
        let phase: Double
        let period: Double
        let near: Bool
    }
    private static let stars: [Star] = (0..<180).map { (index: Int) -> Star in
        let x = Double((index * 347 + 43) % 1301) / 1301.0
        let y = Double((index * 571 + 179) % 1297) / 1297.0
        let radius: Double = index % 17 == 0 ? 1.65 : index % 5 == 0 ? 1.0 : 0.55
        return Star(x: x, y: y, radius: radius, phase: Double(index) * 2.399,
                    period: Double(12 + index % 19), near: index % 5 == 0)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.midnight, Theme.deep, Color(red: 3/255, green: 8/255, blue: 17/255)],
                           startPoint: .top, endPoint: .bottom)
            TimelineView(.animation(minimumInterval: 1.0 / 24, paused: isPaused || scenePhase != .active)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    for star in Self.stars {
                        let drift = star.near ? 8.0 : 3.0
                        let x = star.x * size.width + sin(time / 95 + star.phase) * drift
                        let y = star.y * size.height + cos(time / 120 + star.phase) * drift * 0.6
                        let twinkle = 0.65 + 0.25 * sin(time * 2 * .pi / star.period + star.phase)
                        // Keep the input area quiet without drawing a panel over the sky.
                        let distance = hypot((star.x - 0.5) * 1.5, star.y - 0.5)
                        let quiet = min(1, max(0.2, distance * 1.5))
                        let tint = star.near ? Theme.cream : Color(red: 0.72, green: 0.83, blue: 1)
                        let opacity = twinkle * quiet
                        let point = CGRect(x: x, y: y, width: star.radius * 2, height: star.radius * 2)
                        context.fill(Path(ellipseIn: point), with: .color(tint.opacity(opacity)))
                        if star.radius > 1.5 {
                            let center = CGPoint(x: point.midX, y: point.midY)
                            var cross = Path()
                            cross.move(to: CGPoint(x: center.x - 4, y: center.y))
                            cross.addLine(to: CGPoint(x: center.x + 4, y: center.y))
                            cross.move(to: CGPoint(x: center.x, y: center.y - 4))
                            cross.addLine(to: CGPoint(x: center.x, y: center.y + 4))
                            context.stroke(cross, with: .color(tint.opacity(opacity * 0.4)), lineWidth: 0.5)
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
