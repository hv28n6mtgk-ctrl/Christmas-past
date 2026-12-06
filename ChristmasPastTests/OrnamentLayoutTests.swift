import CoreGraphics
import Testing
@testable import ChristmasPast

struct OrnamentLayoutTests {
    @Test(arguments: 1...20)
    func everyOrnamentHangsFullyOnTheTree(count: Int) {
        let layout = OrnamentLayout(count: count)
        #expect(layout.slots.count == count)
        #expect(layout.rowCounts.reduce(0, +) == count)

        for slot in layout.slots {
            #expect(
                TreeGeometry.contains(center: slot.center, radius: layout.baubleSize / 2),
                "bauble at (\(slot.center.x), \(slot.center.y)) hangs off the branches"
            )
        }
    }

    @Test(arguments: 1...20)
    func nameTagsStayOnTheTreeAndClearOfOthers(count: Int) {
        let layout = OrnamentLayout(count: count)
        let r = layout.baubleSize / 2
        let k = layout.baubleSize / 56
        let tagHeight = layout.tagFontSize * 1.2 + 4 * layout.tagFontSize / 11

        // The bauble with its cap, and a typical name tag under it (as OrnamentBauble draws them).
        let baubles = layout.slots.map { CGRect(x: $0.center.x - r, y: $0.center.y - r - 7 * k, width: 2 * r, height: 2 * r + 7 * k) }
        let tags = layout.slots.map { slot in
            let width = min(slot.maxTagWidth, 62)
            return CGRect(x: slot.center.x - width / 2, y: slot.center.y + r + 4 * k, width: width, height: tagHeight)
        }
        func overlaps(_ a: CGRect, _ b: CGRect) -> Bool {
            let overlap = a.intersection(b)
            return !overlap.isNull && overlap.width > 1 && overlap.height > 1
        }
        for tag in tags {
            // A tag hangs from the branches: it may dip below a tier's edge, but its top is on the tree.
            let reach = TreeGeometry.halfWidth(atY: tag.minY + 1)
            #expect(max(abs(tag.minX - 195), abs(tag.maxX - 195)) <= reach + 5, "tag at y=\(tag.minY) hangs off the side")
        }
        for i in tags.indices {
            for j in baubles.indices where i != j {
                #expect(!overlaps(tags[i], baubles[j]), "tag \(i) covers ornament \(j)")
                #expect(j <= i || !overlaps(tags[i], tags[j]), "tags \(i) and \(j) overlap")
            }
        }
    }

    @Test(arguments: 1...20)
    func rowsAreCenteredAndTheTopStaysSingle(count: Int) {
        let layout = OrnamentLayout(count: count)
        if layout.rowCounts.count > 1 {
            #expect(layout.rowCounts[0] == 1)
        }
        // Each row is symmetric around the trunk, with room between neighbors for their tags.
        var index = 0
        for n in layout.rowCounts {
            let xs = layout.slots[index..<index + n].map(\.center.x)
            let middle = xs.reduce(0, +) / CGFloat(n)
            #expect(abs(middle - 195) < 0.01)
            for (a, b) in zip(xs, xs.dropFirst()) {
                #expect(b - a >= OrnamentLayout.minimumSpacing(for: layout.baubleSize) - 0.01)
            }
            index += n
        }
    }

    @Test func baublesShrinkOnlyAsTheTreeFills() {
        #expect(OrnamentLayout(count: 8).baubleSize == 56)  // the mockup's size
        #expect(OrnamentLayout(count: 20).baubleSize == 36)
        let sizes = (1...20).map { OrnamentLayout(count: $0).baubleSize }
        #expect(sizes == sizes.sorted(by: >))
    }
}
