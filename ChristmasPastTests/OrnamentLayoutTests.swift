import CoreGraphics
import Testing
@testable import ChristmasPast

struct OrnamentLayoutTests {
    @Test(arguments: 1...20)
    func everyOrnamentGetsAHookOnTheTree(count: Int) {
        let layout = OrnamentLayout(count: count)
        #expect(layout.slots.count == count)
        #expect(layout.rowCounts.reduce(0, +) == count)

        for slot in layout.slots {
            let reach = TreeGeometry.halfWidth(atY: slot.center.y)
            #expect(reach > 0, "hook at y=\(slot.center.y) is off the tree")
            #expect(abs(slot.center.x - 195) <= reach, "hook at x=\(slot.center.x) hangs off the branches")
        }
    }

    @Test(arguments: 1...20)
    func rowsAreCenteredAndTheTopStaysSingle(count: Int) {
        let layout = OrnamentLayout(count: count)
        if layout.rowCounts.count > 1 {
            #expect(layout.rowCounts[0] == 1)
        }
        // Each row is symmetric around the trunk.
        var index = 0
        for n in layout.rowCounts {
            let xs = layout.slots[index..<index + n].map(\.center.x)
            let middle = xs.reduce(0, +) / CGFloat(n)
            #expect(abs(middle - 195) < 0.01)
            index += n
        }
    }

    @Test func eightMatchesTheMockupSize() {
        #expect(OrnamentLayout(count: 8).baubleSize == 56)
        #expect(OrnamentLayout(count: 20).baubleSize == 40)
    }
}
