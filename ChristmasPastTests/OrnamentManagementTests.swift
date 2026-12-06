import CoreData
import Foundation
import Testing
@testable import ChristmasPast

/// Settings → Ornaments: changing the hook order, and deleting an ornament.
@MainActor
struct OrnamentManagementTests {
    private func makeTree(_ names: [String]) -> (PersistenceController, Tree) {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Our Christmas Tree", ownerID: "dad", ownerName: "Dad", in: persistence)
        for name in names {
            tree.addOrnament(named: name, color: .red, in: persistence)
        }
        return (persistence, tree)
    }

    private func order(_ tree: Tree) -> [String] {
        tree.familyOrnaments.map { $0.name ?? "" }
    }

    @Test func draggingChangesTheHookOrder() {
        let (persistence, tree) = makeTree(["A", "B", "C", "D"])
        defer { withExtendedLifetime(persistence) {} }  // the in-memory store must outlive the test

        // Drag A down below C (a list reports that as "to offset 3").
        tree.moveOrnaments(fromOffsets: [0], toOffset: 3)
        #expect(order(tree) == ["B", "C", "A", "D"])

        // Drag D to the top.
        tree.moveOrnaments(fromOffsets: [3], toOffset: 0)
        #expect(order(tree) == ["D", "B", "C", "A"])

        // Drag to the very end.
        tree.moveOrnaments(fromOffsets: [0], toOffset: 4)
        #expect(order(tree) == ["B", "C", "A", "D"])
        #expect(tree.familyOrnaments.map(\.position) == [0, 1, 2, 3])
    }

    @Test func deletingTakesItsPhotosAndClosesTheGap() {
        let (persistence, tree) = makeTree(["A", "B", "C"])
        let b = tree.familyOrnaments[1]
        let photo = persistence.insert(MediaItem.self, alongside: b)
        photo.uuid = UUID()
        photo.ornament = b
        persistence.save()

        tree.deleteOrnament(b)
        persistence.save()

        #expect(order(tree) == ["A", "C"])
        #expect(tree.familyOrnaments.map(\.position) == [0, 1])
        let photos = try? persistence.container.viewContext.count(for: MediaItem.fetchRequest())
        #expect(photos == 0)
    }

    @Test func peopleOnADeletedOrnamentStayJustLooking() {
        let (persistence, tree) = makeTree(["Sarah & Mike", "Emma"])
        let sarahs = tree.familyOrnaments[0]
        let sarah = tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)
        let mike = tree.join(userID: "mike", name: "Mike", ornament: sarahs, in: persistence)
        mike.memberRole = .coOwner

        tree.deleteOrnament(sarahs)
        persistence.save()

        #expect(tree.allMembers.contains(sarah))
        #expect(sarah.ornament == nil)
        #expect(sarah.memberRole == .viewer)
        // A co-owner keeps running the tree.
        #expect(mike.ornament == nil)
        #expect(mike.memberRole == .coOwner)
    }

    @Test func theStarCantBeDeleted() {
        let (persistence, tree) = makeTree(["A"])
        let star = tree.star!

        tree.deleteOrnament(star)
        persistence.save()

        #expect(tree.star == star)
        #expect(!star.isDeleted)
    }
}
