import CoreGraphics

/// Where ornaments hang for a tree with `count` of them (1 to 20), in the 390×640 design space.
///
/// Rather than 20 fixed hooks, the layout picks how many rows to use and how big the baubles are
/// for the count, then fills rows so the tree looks full and balanced whether it has 3 or 20:
/// one ornament alone at the top under the star, wider rows getting more ornaments.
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

    private static let centerX: CGFloat = 195
    private static let widestSpacing: CGFloat = 100

    /// Row heights for each number of rows, chosen to sit on the wide part of each tier
    /// and avoid the narrow "waists" between tiers.
    private static let rowYs: [[CGFloat]] = [
        [352],
        [290, 470],
        [226, 352, 482],
        [190, 312, 446, 522],
        [150, 236, 322, 446, 522],
        [140, 215, 290, 362, 446, 522],
    ]

    init(count: Int) {
        let count = min(max(count, 0), TreeRules.maxOrnaments)
        guard count > 0 else {
            baubleSize = 56
            tagFontSize = 11
            slots = []
            rowCounts = []
            return
        }

        baubleSize = switch count {
        case ...8: 56
        case ...12: 50
        case ...16: 44
        default: 40
        }
        tagFontSize = count > 12 ? 10 : 11

        let rowCount = switch count {
        case ...2: 1
        case ...4: 2
        case ...7: 3
        case ...11: 4
        case ...15: 5
        default: 6
        }
        let ys = Self.rowYs[rowCount - 1]

        // Room each side of center for bauble centers. Baubles may hang a little past the branches.
        let rooms = ys.map { TreeGeometry.halfWidth(atY: $0) - 6 }

        // Every row starts with one; extra ornaments go to the row with the most room per ornament.
        // The top row stays a single ornament (unless the whole tree is one row).
        var counts = Array(repeating: 1, count: rowCount)
        var remaining = count - rowCount
        while remaining > 0 {
            let candidates = rowCount == 1 ? [0] : Array(1..<rowCount)
            let best = candidates.max { rooms[$0] / CGFloat(counts[$0]) < rooms[$1] / CGFloat(counts[$1]) }!
            counts[best] += 1
            remaining -= 1
        }
        rowCounts = counts

        var slots: [Slot] = []
        for (row, y) in ys.enumerated() {
            let n = counts[row]
            let spacing = n > 1 ? min(Self.widestSpacing, 2 * rooms[row] / CGFloat(n - 1)) : Self.widestSpacing
            let maxTagWidth = n > 1 ? min(110, spacing - 4) : 110
            for i in 0..<n {
                let x = Self.centerX + (CGFloat(i) - CGFloat(n - 1) / 2) * spacing
                slots.append(Slot(center: CGPoint(x: x, y: y), maxTagWidth: maxTagWidth))
            }
        }
        self.slots = slots
    }
}
