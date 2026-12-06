import CoreGraphics

/// Where ornaments hang for a tree with `count` of them (1 to 20), in the 390×640 design space.
///
/// The bauble size and the row heights are picked for the count. Each row then holds only as many
/// ornaments as fit with the whole bauble on the branches, so nothing hangs off the edge of the tree:
/// one ornament alone at the top under the star, wider rows getting more ornaments.
/// To change the look, adjust `baubleSize(for:)`, `rowCount(for:)` and `rowYs` (the tests check
/// that every count still fits on the tree without overlapping).
struct OrnamentLayout {
    struct Slot {
        /// Center of the bauble.
        let center: CGPoint
        /// Widest the name tag may be before it's cut off with "…".
        let maxTagWidth: CGFloat
    }

    let baubleSize: CGFloat
    let tagFontSize: CGFloat
    /// Top to bottom, left to right. Ornament `i` (in position order) hangs on `slots[i]`.
    let slots: [Slot]
    /// How many ornaments are on each row, top to bottom.
    let rowCounts: [Int]

    /// Worked out once per count, since the tree screen asks on every redraw.
    init(count: Int) {
        self = Self.all[min(max(count, 0), TreeRules.maxOrnaments)]
    }

    private static let all: [OrnamentLayout] = (0...TreeRules.maxOrnaments).map { OrnamentLayout(computing: $0) }

    private static let centerX: CGFloat = 195
    private static let widestSpacing: CGFloat = 100

    static func baubleSize(for count: Int) -> CGFloat {
        switch count {
        case ...8: 56
        case ...12: 48
        case ...15: 44
        case ...17: 40
        default: 36
        }
    }

    private static func rowCount(for count: Int) -> Int {
        switch count {
        case ...2: 1
        case ...4: 2
        case ...6: 3
        case ...10: 4
        case ...14: 5
        case ...17: 6
        default: 7
        }
    }

    /// Row heights for each number of rows. They sit on the wide lower part of each tier, clear of
    /// the narrow "waists" between tiers, and far enough apart that name tags don't touch the row below.
    /// A name tag may hang below a tier's edge (like the bottom row's do), but its top stays on the branches.
    private static let rowYs: [[CGFloat]] = [
        [340],
        [292, 480],
        [220, 350, 500],
        [176, 312, 436, 524],
        [160, 250, 340, 450, 524],
        [134, 204, 282, 356, 452, 526],
        [124, 184, 244, 302, 362, 462, 530],
    ]

    /// Closest two ornaments in a row may be, center to center, so their name tags still have room.
    static func minimumSpacing(for baubleSize: CGFloat) -> CGFloat {
        max(baubleSize + 12, 58)
    }

    private init(computing count: Int) {
        let size = Self.baubleSize(for: count)
        baubleSize = size
        tagFontSize = size >= 48 ? 11 : 10
        guard count > 0 else {
            slots = []
            rowCounts = []
            return
        }

        let ys = Self.rowYs[Self.rowCount(for: count) - 1]
        let rowCount = ys.count
        // How far each side of center a bauble can hang and stay on the tree, and how many fit across.
        let reaches = ys.map { TreeGeometry.reach(atY: $0, radius: size / 2) }
        let spacing = Self.minimumSpacing(for: size)
        let capacities = reaches.map { $0 < 0 ? 0 : 1 + Int(2 * $0 / spacing) }

        // Every row starts with one; extra ornaments go to the row with the most room per ornament,
        // among rows that still have space. The top row stays single (unless the tree is one row).
        var counts = Array(repeating: 1, count: rowCount)
        var remaining = count - rowCount
        let growable = rowCount == 1 ? [0] : Array(1..<rowCount)
        while remaining > 0 {
            let open = growable.filter { counts[$0] < capacities[$0] }
            // Never happens for 1–20 (the tests check), but if the table is changed badly, crowd the bottom row.
            let best = open.max { reaches[$0] / CGFloat(counts[$0]) < reaches[$1] / CGFloat(counts[$1]) } ?? rowCount - 1
            counts[best] += 1
            remaining -= 1
        }
        rowCounts = counts

        var slots: [Slot] = []
        for (row, y) in ys.enumerated() {
            let n = counts[row]
            let gap = n > 1 ? min(Self.widestSpacing, 2 * max(reaches[row], 0) / CGFloat(n - 1)) : Self.widestSpacing
            let maxTagWidth = n > 1 ? min(110, gap - 4) : 110
            for i in 0..<n {
                let x = Self.centerX + (CGFloat(i) - CGFloat(n - 1) / 2) * gap
                slots.append(Slot(center: CGPoint(x: x, y: y), maxTagWidth: maxTagWidth))
            }
        }
        self.slots = slots
    }
}

extension TreeGeometry {
    /// Room left between a bauble and the edge of the branches.
    static let ornamentMargin: CGFloat = 3

    /// Whether a circle sits entirely on the tree (checked all the way round its edge).
    static func contains(center: CGPoint, radius: CGFloat) -> Bool {
        let samples = 48
        for k in 0..<samples {
            let angle = 2 * CGFloat.pi * CGFloat(k) / CGFloat(samples)
            let x = center.x + radius * cos(angle)
            let y = center.y + radius * sin(angle)
            if abs(x - size.width / 2) > halfWidth(atY: y) { return false }
        }
        return true
    }

    /// How far left or right of center a bauble at height `y` can hang with all of it on the branches
    /// (plus a small margin). -1 if it doesn't fit even in the middle.
    static func reach(atY y: CGFloat, radius: CGFloat) -> CGFloat {
        let r = radius + ornamentMargin
        guard contains(center: CGPoint(x: size.width / 2, y: y), radius: r) else { return -1 }
        var low: CGFloat = 0, high: CGFloat = size.width / 2
        for _ in 0..<24 {
            let mid = (low + high) / 2
            if contains(center: CGPoint(x: size.width / 2 + mid, y: y), radius: r) { low = mid } else { high = mid }
        }
        return low
    }
}
