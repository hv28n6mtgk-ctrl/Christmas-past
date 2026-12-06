import CoreGraphics
import Testing
@testable import ChristmasPast

struct OrnamentLayoutTests {
    /// The demo tree's names, in hook order.
    private static let names = DemoData.families.map(\.0)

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

    /// Long names everywhere is the hardest case: every tag takes all the room it's given.
    @Test(arguments: 1...20)
    func nameTagsStayOnTheTreeAndClearOfOthers(count: Int) {
        let layout = OrnamentLayout(count: count)
        let spans = layout.tagSpans(natural: Array(repeating: 200, count: count))
        let r = layout.baubleSize / 2
        let k = layout.baubleSize / 56

        let baubles = layout.slots.map { CGRect(x: $0.center.x - r, y: $0.center.y - r - 7 * k, width: 2 * r, height: 2 * r + 7 * k) }
        let tags = zip(layout.slots, spans).map { slot, span in
            CGRect(x: slot.center.x - span.left, y: layout.tagTop(slot), width: span.width, height: layout.tagHeight)
        }
        func overlaps(_ a: CGRect, _ b: CGRect) -> Bool {
            let overlap = a.intersection(b)
            return !overlap.isNull && overlap.width > 1 && overlap.height > 1
        }
        for tag in tags {
            #expect(tag.width >= 50, "a tag got squeezed to \(tag.width)")
            // A tag hangs from the branches: it may dip below a tier's edge, but its top is on the tree.
            let reach = TreeGeometry.halfWidth(atY: tag.minY + 1)
            #expect(max(abs(tag.minX - 195), abs(tag.maxX - 195)) <= reach + 5.01, "tag at y=\(tag.minY) hangs off the side")
        }
        for i in tags.indices {
            for j in baubles.indices where i != j {
                #expect(!overlaps(tags[i], baubles[j]), "tag \(i) covers ornament \(j)")
                #expect(j <= i || !overlaps(tags[i], tags[j]), "tags \(i) and \(j) overlap")
            }
        }
    }

    @Test func aShortNameLendsItsRoomToItsNeighbors() {
        let layout = OrnamentLayout(count: 20)
        let bottom = layout.slots.indices.filter { layout.slots[$0].row == layout.rowCounts.count - 1 }
        #expect(bottom.count == 5)
        let gap = layout.slots[bottom[1]].center.x - layout.slots[bottom[0]].center.x
        let fairShare = gap - OrnamentLayout.tagGap

        // Everyone long: each gets the fair share, centered.
        var natural = Array(repeating: CGFloat(200), count: 20)
        let even = layout.tagSpans(natural: natural)
        for i in bottom.dropFirst().dropLast() {
            #expect(abs(even[i].width - fairShare) < 0.01)
            #expect(abs(even[i].offset) < 0.01)
        }

        // A short name in the middle ("Liam"): the names beside it get more than their share,
        // sliding toward it but staying under their own ornaments.
        natural[bottom[2]] = 34
        let shared = layout.tagSpans(natural: natural)
        #expect(abs(shared[bottom[2]].width - 34) < 0.01)
        #expect(shared[bottom[1]].width > fairShare + 10)
        #expect(shared[bottom[1]].offset > 0)
        #expect(shared[bottom[3]].width > fairShare + 10)
        #expect(shared[bottom[3]].offset < 0)
        #expect(shared.allSatisfy { abs($0.offset) <= layout.maxTagShift + 0.01 })

        // Tags never grow past their name.
        #expect(layout.tagSpans(natural: Array(repeating: 40, count: 20)).allSatisfy { $0.width <= 40.01 })
    }

    @Test func fewerNamesAreCutOffOnACrowdedTree() {
        let layout = OrnamentLayout(count: 20)
        let natural = Self.names.map { OrnamentLayout.naturalTagWidth($0, fontSize: layout.tagFontSize) }
        let shared = layout.tagSpans(natural: natural).map(\.width)
        let evenSplit = layout.tagSpans(natural: Array(repeating: 200, count: 20)).map(\.width)
        let cutBefore = zip(natural, evenSplit).filter { $0 > $1 + 0.5 }.count
        let cutNow = zip(natural, shared).filter { $0 > $1 + 0.5 }.count
        #expect(cutNow < cutBefore)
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
