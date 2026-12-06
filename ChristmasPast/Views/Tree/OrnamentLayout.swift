import UIKit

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
        /// Which row it hangs on, counting from the top.
        let row: Int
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
            for i in 0..<n {
                let x = Self.centerX + (CGFloat(i) - CGFloat(n - 1) / 2) * gap
                slots.append(Slot(center: CGPoint(x: x, y: y), row: row))
            }
        }
        self.slots = slots
    }
}

// MARK: - Name tags

extension OrnamentLayout {
    /// Widest any name tag gets, even with room to spare.
    static let widestTag: CGFloat = 110
    /// Space kept between two tags side by side.
    static let tagGap: CGFloat = 4

    /// Where the name tag sits under a bauble, and how tall it is (as `OrnamentBauble` draws it).
    func tagTop(_ slot: Slot) -> CGFloat {
        slot.center.y + baubleSize / 2 + 4 * baubleSize / 56
    }

    var tagHeight: CGFloat { tagFontSize * 1.2 + 4 * tagFontSize / 11 }

    /// How much room a name tag gets: its width either side of the bauble's center. A tag can sit a
    /// little off center (toward a neighbor with a short name) so a longer name fits.
    struct TagSpan {
        var left: CGFloat
        var right: CGFloat
        var width: CGFloat { left + right }
        /// How far the tag's center sits from the bauble's center (positive is to the right).
        var offset: CGFloat { (right - left) / 2 }
    }

    /// Farthest a tag may slide off center: it always stays under its own ornament.
    var maxTagShift: CGFloat { baubleSize / 4 }

    /// Room for each name tag, for these names (in slot order).
    func tagSpans(for names: [String]) -> [TagSpan] {
        tagSpans(natural: names.map { Self.naturalTagWidth($0, fontSize: tagFontSize) })
    }

    /// A tag's full width for a name: the text plus its padding (and a point to spare against rounding).
    static func naturalTagWidth(_ name: String, fontSize: CGFloat) -> CGFloat {
        let font = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
        let text = (name as NSString).size(withAttributes: [.font: font]).width
        return ceil(text) + 14 * fontSize / 11 + 2
    }

    /// Shares the room in each row between neighbors: a short name ("Liam") leaves its spare room to the
    /// longer names beside it, so fewer get cut off with "…". Every tag also stays clear of other
    /// ornaments, with its top on the branches.
    func tagSpans(natural: [CGFloat]) -> [TagSpan] {
        precondition(natural.count == slots.count)
        let r = baubleSize / 2
        let k = baubleSize / 56
        let wants = natural.map { min($0, Self.widestTag) }

        // The most room each side of each tag, before thinking about its neighbors in the row.
        let limits: [(left: CGFloat, right: CGFloat)] = slots.map { slot in
            let x = slot.center.x
            let top = tagTop(slot)
            let treeReach = TreeGeometry.halfWidth(atY: top + 1) + 5
            var left = min(x - (Self.centerX - treeReach), x - 2)
            var right = min(Self.centerX + treeReach - x, TreeGeometry.size.width - x - 2)
            // Ornaments on the row below can reach up beside a tag: stop short of them.
            for other in slots where other.row != slot.row {
                guard other.center.y - r - 7 * k < top + tagHeight - 1, other.center.y + r > top + 1 else { continue }
                let dx = other.center.x - x
                guard abs(dx) > r else { continue }
                if dx < 0 { left = min(left, -dx - r - 2) } else { right = min(right, dx - r - 2) }
            }
            return (max(left, 0), max(right, 0))
        }

        func neighbor(_ i: Int, _ step: Int) -> Int? {
            let j = i + step
            return slots.indices.contains(j) && slots[j].row == slots[i].row ? j : nil
        }
        func between(_ i: Int, _ j: Int) -> CGFloat {
            abs(slots[j].center.x - slots[i].center.x) - Self.tagGap
        }

        // First, centered: shortest names first, so each longer one gets what its neighbors left.
        // A neighbor not sized yet has a longer name, and gets at least half the space between.
        var spans = [TagSpan?](repeating: nil, count: slots.count)
        let order = slots.indices.sorted { wants[$0] < wants[$1] }
        for i in order {
            var half = min(wants[i] / 2, limits[i].left, limits[i].right)
            if let j = neighbor(i, -1) { half = min(half, spans[j].map { between(i, j) - $0.right } ?? between(i, j) / 2) }
            if let j = neighbor(i, 1) { half = min(half, spans[j].map { between(i, j) - $0.left } ?? between(i, j) / 2) }
            spans[i] = TagSpan(left: max(half, 0), right: max(half, 0))
        }

        // Then anyone still cut short slides toward whichever side has room to spare.
        for i in order {
            guard var span = spans[i] else { continue }
            let need = wants[i] - span.width
            guard need > 0.5 else { continue }
            var roomLeft = limits[i].left
            var roomRight = limits[i].right
            if let j = neighbor(i, -1), let other = spans[j] { roomLeft = min(roomLeft, between(i, j) - other.right) }
            if let j = neighbor(i, 1), let other = spans[j] { roomRight = min(roomRight, between(i, j) - other.left) }
            let spareLeft = max(roomLeft - span.left, 0)
            let spareRight = max(roomRight - span.right, 0)
            var growLeft = min(spareLeft, need / 2)
            var growRight = min(spareRight, need - growLeft)
            growLeft = min(spareLeft, need - growRight)
            // Keep it under its ornament.
            growRight = min(growRight, growLeft + 2 * maxTagShift + (span.left - span.right))
            growLeft = min(growLeft, growRight + 2 * maxTagShift + (span.right - span.left))
            span.left += max(growLeft, 0)
            span.right += max(growRight, 0)
            spans[i] = span
        }
        return spans.map { $0 ?? TagSpan(left: 0, right: 0) }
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
