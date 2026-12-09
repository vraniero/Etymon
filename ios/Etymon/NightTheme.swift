import SwiftUI

/// The home screen's night, for the screens behind it: a deep navy sky with a warm glow and
/// coloured motes drifting up (still under Reduce Motion), and glassy cards edged in a
/// mode's colour.
struct NightSky: View {
    /// Where the warm glow sits, in fractions of the size.
    var glow = UnitPoint(x: 0.5, y: 0.35)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    private static let motes: [(x: CGFloat, y: CGFloat, speed: CGFloat, size: CGFloat, color: Color)] = {
        var rng = SeededRandom(seed: 11)
        let colors = [IconPalette.gold, IconPalette.mint, IconPalette.violet, IconPalette.sky,
                      IconPalette.coral, IconPalette.lavender]
        return (0..<36).map { i in
            (rng.next(), rng.next(), 0.004 + rng.next() * 0.012, 0.8 + rng.next() * 1.6,
             colors[i % colors.count])
        }
    }()

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.10, blue: 0.30), IconPalette.navy],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [IconPalette.deep.opacity(0.9), .clear], center: glow,
                           startRadius: 0, endRadius: 420)
            RadialGradient(colors: [IconPalette.violet.opacity(0.16), .clear],
                           center: UnitPoint(x: 0.9, y: 0.0), startRadius: 0, endRadius: 320)
            TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSince(start)
                Canvas { context, size in
                    for m in Self.motes {
                        let y = (m.y - CGFloat(t) * m.speed).truncatingRemainder(dividingBy: 1)
                        let p = CGPoint(x: m.x * size.width + sin(t * 0.3 + Double(m.y) * 9) * 6,
                                        y: (y < 0 ? y + 1 : y) * size.height)
                        let alpha = 0.18 + 0.16 * sin(t * 1.1 + Double(m.x) * 20)
                        context.fill(Path(ellipseIn: CGRect(x: p.x - m.size, y: p.y - m.size,
                                                            width: 2 * m.size, height: 2 * m.size)),
                                     with: .color(m.color.opacity(alpha)))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    /// A card of frosted night glass, edged in `color`.
    func nightCard(_ color: Color = .white, tint: Double = 0.07, radius: CGFloat = 16) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius)
                .fill(LinearGradient(colors: [color.opacity(tint + 0.05), color.opacity(tint * 0.4)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: radius)
                .fill(.white.opacity(0.04))
            RoundedRectangle(cornerRadius: radius)
                .stroke(LinearGradient(colors: [color.opacity(0.55), color.opacity(0.12)],
                                       startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
    }
}

/// A big, glowing call to action in a mode's colour.
struct GlowButtonStyle: ButtonStyle {
    var color: Color

    func makeBody(configuration: Configuration) -> some View {
        GlowLabel(configuration: configuration, color: color)
    }

    private struct GlowLabel: View {
        let configuration: Configuration
        let color: Color
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            configuration.label
                .font(.headline)
                .foregroundStyle(IconPalette.navy.opacity(enabled ? 1 : 0.6))
                .padding(.horizontal, 22).padding(.vertical, 13)
                .background(
                    Capsule().fill(LinearGradient(colors: [color.mix(with: .white, by: 0.25), color],
                                                  startPoint: .top, endPoint: .bottom)))
                .shadow(color: color.opacity(!enabled ? 0 : configuration.isPressed ? 0.2 : 0.55), radius: 14)
                .opacity(enabled ? 1 : 0.4)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.spring(duration: 0.25), value: configuration.isPressed)
        }
    }
}
