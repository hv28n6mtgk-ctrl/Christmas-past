import CoreData
import Foundation
import Testing
@testable import ChristmasPast

/// Joining, roles and the words used for people.
@MainActor
struct FamilyTests {
    private func makeTree() -> (PersistenceController, Tree, Ornament, Ornament) {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Our Christmas Tree", ownerID: "dad", ownerName: "Dad", in: persistence)
        let sarahs = tree.addOrnament(named: "Sarah & Mike", color: .red, in: persistence)!
        let emmas = tree.addOrnament(named: "Emma", color: .gold, in: persistence)!
        return (persistence, tree, sarahs, emmas)
    }

    @Test func joiningPutsYouOnYourOrnament() {
        let (persistence, tree, sarahs, _) = makeTree()
        let sarah = tree.join(userID: "sarah", name: "  Sarah ", ornament: sarahs, in: persistence)

        #expect(sarah.name == "Sarah")
        #expect(sarah.memberRole == .family)
        #expect(sarah.ornament == sarahs)
        #expect(sarah.objectID.persistentStore == tree.objectID.persistentStore)
        let permissions = tree.permissions(forUserID: "sarah", isOwner: false)
        #expect(permissions.canEdit(sarahs))
        #expect(!permissions.canManageTree)
    }

    /// Joining makes the tree screen appear while the join is still being saved, and that screen saves too.
    /// That second save used to fail and undo the join, so people landed back on "Which one is you?".
    @Test func savingDuringASaveKeepsTheJoin() {
        let (persistence, tree, sarahs, _) = makeTree()
        persistence.save()
        let context = persistence.container.viewContext
        var overlapped = 0
        let observer = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextWillSave, object: context, queue: nil
        ) { _ in
            guard overlapped == 0 else { return }
            overlapped += 1
            persistence.save()
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)
        let saved = persistence.save()

        #expect(overlapped == 1)
        #expect(saved)
        #expect(tree.member(withUserID: "sarah")?.ornament == sarahs)
        #expect(!context.hasChanges)
    }

    @Test func justLookingCanSeeButNotEdit() {
        let (persistence, tree, sarahs, _) = makeTree()
        let jo = tree.join(userID: "jo", name: "Grandma Jo", ornament: nil, in: persistence)

        #expect(jo.memberRole == .viewer)
        #expect(jo.isJustLooking)
        #expect(jo.placeText == "Just looking")
        #expect(!tree.permissions(forUserID: "jo", isOwner: false).canEdit(sarahs))
    }

    @Test func joiningAgainUpdatesInsteadOfAddingTwice() {
        let (persistence, tree, sarahs, emmas) = makeTree()
        tree.join(userID: "mike", name: "Mike", ornament: sarahs, in: persistence)
        tree.join(userID: "mike", name: "", ornament: emmas, in: persistence)

        let mikes = tree.allMembers.filter { $0.userID == "mike" }
        #expect(mikes.count == 1)
        #expect(mikes.first?.name == "Mike")
        #expect(mikes.first?.ornament == emmas)
    }

    @Test func duplicateRowsAreTidied() {
        let (persistence, tree, sarahs, _) = makeTree()
        let first = tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)
        first.joinedAt = Date(timeIntervalSince1970: 0)
        // A second phone adds its own row at the same moment.
        let extra = persistence.insert(Member.self, alongside: tree)
        extra.userID = "sarah"
        extra.joinedAt = Date()
        extra.tree = tree
        persistence.save()

        tree.removeDuplicateMembers(for: "sarah")
        persistence.save()
        #expect(tree.allMembers.filter { $0.userID == "sarah" } == [first])
    }

    @Test func coOwnersKeepTheirRoleWhenMoved() {
        let (persistence, tree, sarahs, emmas) = makeTree()
        let sarah = tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)

        sarah.setCoOwner(true)
        #expect(sarah.memberRole == .coOwner)
        #expect(tree.permissions(forUserID: "sarah", isOwner: false).canEdit(emmas))
        #expect(!tree.permissions(forUserID: "sarah", isOwner: false).canRemovePeople)

        sarah.move(to: nil)
        #expect(sarah.memberRole == .coOwner)
        #expect(sarah.placeText == "No ornament")

        sarah.setCoOwner(false)
        #expect(sarah.memberRole == .viewer)
    }

    @Test func viewOnlyEndsCoOwnerButNotOwner() {
        let (persistence, tree, sarahs, _) = makeTree()
        let sarah = tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)
        sarah.setCoOwner(true)
        sarah.makeViewOnly()
        #expect(sarah.memberRole == .viewer)
        #expect(sarah.ornament == nil)

        let dad = tree.owner!
        dad.makeViewOnly()
        dad.setCoOwner(true)
        #expect(dad.memberRole == .owner)
    }

    @Test func peopleSummaryReadsNaturally() {
        let (persistence, tree, sarahs, emmas) = makeTree()
        #expect(sarahs.peopleSummary == "No one yet")
        tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)
        #expect(sarahs.peopleSummary == "Sarah is on this one")
        tree.join(userID: "mike", name: "Mike", ornament: sarahs, in: persistence)
        #expect(sarahs.peopleSummary == "Sarah and Mike are on this one")
        tree.join(userID: "kid", name: "Lily", ornament: sarahs, in: persistence)
        #expect(sarahs.peopleSummary == "Sarah, Mike and 1 more are on this one")
        #expect(emmas.peopleSummary == "No one yet")
    }

    @Test func membersScreenGroups() {
        let (persistence, tree, sarahs, emmas) = makeTree()
        tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence).setCoOwner(true)
        tree.join(userID: "emma", name: "Emma", ornament: emmas, in: persistence)
        tree.join(userID: "jo", name: "Jo", ornament: nil, in: persistence)

        let groups = MemberGroups(tree.allMembers)
        #expect(groups.owner.map(\.name) == ["Dad"])
        #expect(groups.coOwners.map(\.name) == ["Sarah"])
        #expect(groups.onOrnaments.map(\.name) == ["Emma"])
        #expect(groups.justLooking.map(\.name) == ["Jo"])
        #expect(tree.ownerName == "Dad")
    }

    @Test func personActionsFollowTheRules() {
        let (persistence, tree, sarahs, _) = makeTree()
        let sarah = tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)
        let jo = tree.join(userID: "jo", name: "Jo", ornament: nil, in: persistence)
        let dad = tree.owner!

        let asOwner = tree.permissions(forUserID: "dad", isOwner: true)
        #expect(PersonAction.available(for: sarah, permissions: asOwner, isMe: false)
                == [.makeCoOwner, .changeOrnament, .makeViewOnly, .remove])
        #expect(PersonAction.available(for: jo, permissions: asOwner, isMe: false)
                == [.makeCoOwner, .giveOrnament, .remove])
        #expect(PersonAction.available(for: dad, permissions: asOwner, isMe: true) == [.giveOrnament])

        let asFamily = tree.permissions(forUserID: "sarah", isOwner: false)
        #expect(PersonAction.available(for: jo, permissions: asFamily, isMe: false).isEmpty)
    }

    @Test func leavingTheDemoTreeRemovesIt() async throws {
        let (persistence, tree, sarahs, _) = makeTree()
        tree.join(userID: "sarah", name: "Sarah", ornament: sarahs, in: persistence)
        persistence.save()

        try await persistence.leave(tree, userID: "sarah")
        let trees = try persistence.container.viewContext.fetch(NSFetchRequest<Tree>(entityName: "Tree"))
        #expect(trees.isEmpty)
    }
}
