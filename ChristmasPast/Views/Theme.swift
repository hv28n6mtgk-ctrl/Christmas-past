import SwiftUI

/// Colors from the approved mockup (mockup/*.dc.html).
enum Theme {
    static let night = Color(hex: 0x0F1B2D)      // sky behind the tree
    static let cream = Color(hex: 0xF6EFE2)      // titles, name tags
    static let mist = Color(hex: 0xAEBBCC)       // secondary text on the night sky
    static let starGold = Color(hex: 0xF2C14E)
    static let paleGold = Color(hex: 0xFFE7A3)   // "your ornament" glow, star outline
    static let ink = Color(hex: 0x2A211A)        // text on cream cards
    static let paper = Color(hex: 0xFFFDF8)      // cards, text fields

    // Inside an ornament
    static let page = Color(hex: 0xF7F1E6)       // page behind the gallery
    static let headerText = Color(hex: 0xFFF8EC) // text on the colored header
    static let brown = Color(hex: 0x8A5A3C)      // "OUR MESSAGE", pencil
    static let muted = Color(hex: 0x6F5F50)      // counts, hints
    static let signature = Color(hex: 0x6B5A4A)
    static let cardBorder = Color(hex: 0xE8DCC8)
    static let fieldBorder = Color(hex: 0xCDBFA8)
    static let navyButton = Color(hex: 0x1E2B40) // Save on the customize screen
    static let placeholder = Color(hex: 0xEADFCB)
    static let rowDivider = Color(hex: 0xEFE6D8)
    static let lookingAvatar = Color(hex: 0x7D6F5E) // "just looking" people
    static let disabledText = Color(hex: 0x8C8174)

    static let treeDark = Color(hex: 0x1B5538)
    static let treeMid = Color(hex: 0x226549)
    static let treeLight = Color(hex: 0x2A7553)
    static let trunk = Color(hex: 0x5B3B24)
    static let garland = Color(hex: 0xD9A441)
    static let warmLight = Color(hex: 0xFFD98A)
    static let multicolorLights: [Color] = [0xFF7B7B, 0xFFD45C, 0x7CC4FF, 0x8BE59A, 0xF7A6FF].map { Color(hex: $0) }
}

extension OrnamentColor {
    /// The bauble's radial gradient: highlight (top-left), middle, shadow.
    var gradientColors: [Color] {
        switch self {
        case .red: [Color(hex: 0xE56B6B), Color(hex: 0xC33B3B), Color(hex: 0x8C2229)]
        case .gold: [Color(hex: 0xF3D27A), Color(hex: 0xD9A52B), Color(hex: 0x9C7114)]
        case .silver: [Color(hex: 0xF2F4F6), Color(hex: 0xB8C0C8), Color(hex: 0x7F8892)]
        case .green: [Color(hex: 0x79C08F), Color(hex: 0x3F8F5A), Color(hex: 0x26603A)]
        case .blue: [Color(hex: 0x74A7E0), Color(hex: 0x2F6FB5), Color(hex: 0x1C4A80)]
        case .purple: [Color(hex: 0xB08AD6), Color(hex: 0x7A4FA8), Color(hex: 0x523272)]
        }
    }

    /// Solid color behind the ornament screen's header (deeper than the bauble so cream text reads well).
    var headerColor: Color {
        switch self {
        case .red: Color(hex: 0xA8323A)
        case .gold: Color(hex: 0x8F6A16)
        case .silver: Color(hex: 0x6E7782)
        case .green: Color(hex: 0x2F7148)
        case .blue: Color(hex: 0x275E9C)
        case .purple: Color(hex: 0x66408F)
        }
    }

    /// The initial circle beside a person on the Family members screen.
    var avatarColor: Color {
        switch self {
        case .red: Color(hex: 0xC33B3B)
        case .gold: Color(hex: 0xB07D12)
        case .silver: Color(hex: 0x6F7883)
        case .green: Color(hex: 0x3F8F5A)
        case .blue: Color(hex: 0x2F6FB5)
        case .purple: Color(hex: 0x7A4FA8)
        }
    }

    /// Lit from the top-left, like the mockup's `radial-gradient(circle at 35% 30%, …)`.
    func gradient(diameter: CGFloat) -> RadialGradient {
        RadialGradient(
            stops: [
                .init(color: gradientColors[0], location: 0),
                .init(color: gradientColors[1], location: 0.55),
                .init(color: gradientColors[2], location: 1),
            ],
            center: UnitPoint(x: 0.35, y: 0.3),
            startRadius: 0,
            endRadius: diameter * 0.955  // distance to the farthest corner, as CSS does
        )
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension View {
    /// Keeps a button or title in a screen's top-leading corner clear of the window's close and
    /// resize buttons (an iPad app in a resized window). `resize` narrows the view instead of
    /// sliding it over. Anywhere without those buttons, nothing moves.
    @ViewBuilder func clearOfWindowControls(resize: Bool = false) -> some View {
        if #available(iOS 26, *) {
            containerCornerOffset(.leading, sizeToFit: resize)
        } else {
            self
        }
    }
}

extension View {
    /// How far the window's close and resize buttons reach in from the leading edge (0 when there
    /// are none). For a top bar that scrolls with the page, where `clearOfWindowControls` can't
    /// reach: read it outside the scroll view and pass it in.
    func readWindowControlsWidth(into width: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { proxy in
            if #available(iOS 26, *) {
                proxy.containerCornerInsets.topLeading.width
            } else {
                0
            }
        } action: { width.wrappedValue = $0 }
    }
}
