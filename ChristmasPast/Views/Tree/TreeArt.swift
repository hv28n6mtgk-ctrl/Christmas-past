import SwiftUI

/// The tree is drawn in a fixed 390×640 design space (the mockup's size) and scaled to fit the screen.
enum TreeGeometry {
    static let size = CGSize(width: 390, height: 640)

    struct Tier {
        let apex: CGPoint
        let left: CGPoint
        let right: CGPoint
        let color: Color
    }

    /// Bottom tier first, so higher tiers draw on top.
    static let tiers: [Tier] = [
        Tier(apex: CGPoint(x: 195, y: 300), left: CGPoint(x: 25, y: 560), right: CGPoint(x: 365, y: 560), color: Theme.treeDark),
        Tier(apex: CGPoint(x: 195, y: 160), left: CGPoint(x: 70, y: 380), right: CGPoint(x: 320, y: 380), color: Theme.treeMid),
        Tier(apex: CGPoint(x: 195, y: 60), left: CGPoint(x: 115, y: 230), right: CGPoint(x: 275, y: 230), color: Theme.treeLight),
    ]

    /// The tiers are drawn with a 14pt rounded outline, which makes them 7pt bigger all round.
    static let outline: CGFloat = 7

    struct Garland {
        let start: CGPoint
        let control: CGPoint
        let end: CGPoint
        let lightCount: Int

        func point(at t: CGFloat) -> CGPoint {
            let u = 1 - t
            return CGPoint(
                x: u * u * start.x + 2 * u * t * control.x + t * t * end.x,
                y: u * u * start.y + 2 * u * t * control.y + t * t * end.y
            )
        }
    }

    /// Top to bottom.
    static let garlands: [Garland] = [
        Garland(start: CGPoint(x: 140, y: 175), control: CGPoint(x: 195, y: 205), end: CGPoint(x: 255, y: 180), lightCount: 4),
        Garland(start: CGPoint(x: 112, y: 300), control: CGPoint(x: 195, y: 345), end: CGPoint(x: 280, y: 302), lightCount: 6),
        Garland(start: CGPoint(x: 85, y: 465), control: CGPoint(x: 195, y: 525), end: CGPoint(x: 305, y: 468), lightCount: 8),
    ]

    struct Light {
        let point: CGPoint
        /// Index into the multicolor palette (top-to-bottom order, as in the mockup).
        let colorIndex: Int
        /// Seconds into the 2.4s twinkle cycle.
        let twinkleOffset: Double
        /// Order the light pops on during the reveal (bottom garland first).
        let revealOrder: Int
    }

    static let lights: [Light] = {
        var lights: [Light] = []
        let total = garlands.reduce(0) { $0 + $1.lightCount }
        var index = 0
        var lightsBelow = total
        for garland in garlands {
            lightsBelow -= garland.lightCount
            for k in 0..<garland.lightCount {
                let t = (CGFloat(k) + 0.5) / CGFloat(garland.lightCount)
                lights.append(Light(
                    point: garland.point(at: t),
                    colorIndex: index % Theme.multicolorLights.count,
                    twinkleOffset: (Double(index) * 0.37).truncatingRemainder(dividingBy: 2.4),
                    revealOrder: lightsBelow + k
                ))
                index += 1
            }
        }
        return lights
    }()

    static let starCenter = CGPoint(x: 195, y: 32)
    static let starSize: CGFloat = 60

    /// How far the tree reaches left and right of center at height `y` (including the rounded outline).
    static func halfWidth(atY y: CGFloat) -> CGFloat {
        var widest: CGFloat = 0
        for tier in tiers where y >= tier.apex.y && y <= tier.left.y + outline {
            let t = min(1, (y - tier.apex.y) / (tier.left.y - tier.apex.y))
            widest = max(widest, t * (tier.apex.x - tier.left.x) + outline)
        }
        return widest
    }
}

/// The static parts of the drawing: ground, trunk, tiers, snow on the branches, presents.
struct TreeArtView: View {
    let style: TreeStyle

    var body: some View {
        Canvas { context, size in
            let s = size.width / TreeGeometry.size.width
            context.scaleBy(x: s, y: s)

            context.fill(Path(ellipseIn: CGRect(x: 25, y: 596, width: 340, height: 32)), with: .color(.white.opacity(0.07)))
            context.fill(Path(roundedRect: CGRect(x: 174, y: 552, width: 42, height: 58), cornerRadius: 4), with: .color(Theme.trunk))

            for tier in TreeGeometry.tiers {
                var path = Path()
                path.move(to: tier.apex)
                path.addLine(to: tier.right)
                path.addLine(to: tier.left)
                path.closeSubpath()
                context.fill(path, with: .color(tier.color))
                context.stroke(path, with: .color(tier.color), style: StrokeStyle(lineWidth: TreeGeometry.outline * 2, lineJoin: .round))
            }

            if style == .snowDusted {
                for (start, scallops) in [(CGPoint(x: 108, y: 237), 8), (CGPoint(x: 63, y: 387), 12), (CGPoint(x: 18, y: 567), 16)] {
                    var path = Path()
                    path.move(to: start)
                    for i in 0..<scallops {
                        let x = start.x + CGFloat(i) * 22
                        path.addQuadCurve(to: CGPoint(x: x + 22, y: start.y), control: CGPoint(x: x + 11, y: start.y - 14))
                    }
                    path.closeSubpath()
                    context.fill(path, with: .color(Color(hex: 0xF4F7FB)))
                }
            }

            // Presents
            let red = Color(hex: 0xB53737), ribbonGold = Color(hex: 0xE3B04B), blue = Color(hex: 0x2F6FB5)
            context.fill(Path(roundedRect: CGRect(x: 52, y: 576, width: 44, height: 34), cornerRadius: 3), with: .color(red))
            context.fill(Path(CGRect(x: 71, y: 576, width: 6, height: 34)), with: .color(ribbonGold))
            context.fill(Path(CGRect(x: 52, y: 590, width: 44, height: 6)), with: .color(ribbonGold))
            context.fill(Path(roundedRect: CGRect(x: 296, y: 584, width: 40, height: 26), cornerRadius: 3), with: .color(blue))
            context.fill(Path(CGRect(x: 313, y: 584, width: 6, height: 26)), with: .color(Theme.cream))
            context.fill(Path(CGRect(x: 296, y: 594, width: 40, height: 6)), with: .color(Theme.cream))
        }
    }
}

/// The dotted gold garlands. A Shape so its opacity can animate during the reveal.
struct GarlandShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / TreeGeometry.size.width
        var path = Path()
        for garland in TreeGeometry.garlands {
            path.move(to: garland.start)
            path.addQuadCurve(to: garland.end, control: garland.control)
        }
        return path.applying(CGAffineTransform(scaleX: s, y: s))
    }
}

/// The twinkling bulbs. `litAt` is nil while the tree is dark, the moment the lights were turned on
/// during the reveal, or `.distantPast` when the tree is already lit.
struct TreeLightsView: View {
    let style: LightsStyle
    let litAt: Date?
    let reduceMotion: Bool

    private static let twinklePeriod = 2.4
    private static let popDuration = 0.5

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: litAt == nil || reduceMotion)) { timeline in
            Canvas { context, size in
                let s = size.width / TreeGeometry.size.width
                let now = timeline.date
                for light in TreeGeometry.lights {
                    let color = style == .multicolor ? Theme.multicolorLights[light.colorIndex] : Theme.warmLight
                    let (opacity, scale, glowing) = appearance(of: light, at: now)
                    let center = CGPoint(x: light.point.x * s, y: light.point.y * s)
                    if glowing {
                        context.drawLayer { layer in
                            layer.addFilter(.blur(radius: 4.5 * s))
                            let r = 5.5 * s * scale
                            layer.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(opacity)))
                        }
                    }
                    let r = 3.5 * s * scale
                    context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(opacity)))
                }
            }
        }
    }

    private func appearance(of light: TreeGeometry.Light, at now: Date) -> (opacity: Double, scale: CGFloat, glowing: Bool) {
        guard let litAt else { return (0.18, 1, false) }
        if reduceMotion { return (1, 1, true) }

        let sinceOn = now.timeIntervalSince(litAt)
        let popStart = 0.3 + Double(light.revealOrder) * 0.09
        let local = sinceOn - popStart
        if local < 0 {
            return (0.18, 1, false)
        }
        if local < Self.popDuration {
            // Grow to 1.7× and full brightness by 60%, then settle back.
            let p = local / Self.popDuration
            if p < 0.6 {
                let q = p / 0.6
                return (0.18 + 0.82 * q, 1 + 0.7 * q, true)
            }
            let q = (p - 0.6) / 0.4
            return (1, 1.7 - 0.7 * q, true)
        }
        let phase = (now.timeIntervalSinceReferenceDate - light.twinkleOffset) / Self.twinklePeriod
        let wave = 0.5 - 0.5 * cos(phase * 2 * .pi)
        return (0.35 + 0.65 * wave, 1, true)
    }
}

/// The star on top, as in the mockup's 24×24 path.
struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let points: [CGPoint] = [
            CGPoint(x: 12, y: 2.5), CGPoint(x: 14.9, y: 8.5), CGPoint(x: 21.5, y: 9.4), CGPoint(x: 16.7, y: 14.0),
            CGPoint(x: 17.9, y: 20.5), CGPoint(x: 12, y: 17.4), CGPoint(x: 6.1, y: 20.5), CGPoint(x: 7.3, y: 14.0),
            CGPoint(x: 2.5, y: 9.4), CGPoint(x: 9.1, y: 8.5),
        ]
        let sx = rect.width / 24, sy = rect.height / 24
        var path = Path()
        path.addLines(points.map { CGPoint(x: rect.minX + $0.x * sx, y: rect.minY + $0.y * sy) })
        path.closeSubpath()
        return path
    }
}

struct TreeStarView: View {
    let isLit: Bool
    let size: CGFloat

    var body: some View {
        let unit = size / 24
        StarShape()
            .fill(isLit ? Theme.starGold : Color(hex: 0x5A5034))
            .overlay(
                StarShape().stroke(Theme.paleGold.opacity(isLit ? 1 : 0.5), style: StrokeStyle(lineWidth: 0.8 * unit, lineJoin: .round))
            )
            .frame(width: size, height: size)
            .shadow(color: Theme.starGold.opacity(isLit ? 0.8 : 0), radius: 10 * size / 60)
    }
}
