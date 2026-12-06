import SwiftUI

/// Light snow drifting down the whole screen (18 flakes, as in the mockup).
struct SnowfallView: View {
    let reduceMotion: Bool

    private struct Flake {
        let x: CGFloat        // across a 390pt-wide screen
        let size: CGFloat
        let opacity: Double
        let duration: Double  // seconds to fall the full height
        let offset: Double    // seconds into its fall at time zero
    }

    private static let flakes: [Flake] = (0..<18).map { (j: Int) -> Flake in
        let x = CGFloat((j * 53 + 11) % 390)
        let size = CGFloat(2 + j % 3)
        let opacity = 0.45 + Double(j % 4) * 0.12
        let duration = Double(9 + (j * 7) % 8)
        let offset = (Double(j) * 1.7).truncatingRemainder(dividingBy: 12)
        return Flake(x: x, size: size, opacity: opacity, duration: duration, offset: offset)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let travel = size.height + 80
                for (i, flake) in Self.flakes.enumerated() {
                    let progress: Double = reduceMotion
                        ? Double(i) / Double(Self.flakes.count)
                        : ((t + flake.offset).truncatingRemainder(dividingBy: flake.duration)) / flake.duration
                    let y = -40 + progress * travel
                    let x = flake.x / 390 * size.width
                    let rect = CGRect(x: x, y: y, width: flake.size, height: flake.size)
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(flake.opacity)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
