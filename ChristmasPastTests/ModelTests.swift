import CoreData
import Foundation
import Testing
@testable import ChristmasPast

@MainActor
struct ModelTests {
    private func calendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar().date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test func christmasYearUsesCalendarYear() {
        #expect(MediaItem.christmasYear(for: date(2025, 12, 25), calendar: calendar()) == 2025)
        #expect(MediaItem.christmasYear(for: date(2025, 7, 4), calendar: calendar()) == 2025)
    }

    @Test func earlyJanuaryCountsAsTheChristmasJustPast() {
        #expect(MediaItem.christmasYear(for: date(2026, 1, 1), calendar: calendar()) == 2025)
        #expect(MediaItem.christmasYear(for: date(2026, 1, 6), calendar: calendar()) == 2025)
        #expect(MediaItem.christmasYear(for: date(2026, 1, 7), calendar: calendar()) == 2026)
    }

    @Test func newTreeHasAStarAndAnOwner() {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Our Christmas Tree", ownerID: "dad", ownerName: "Dad", in: persistence)

        #expect(tree.star != nil)
        #expect(tree.familyOrnaments.isEmpty)
        #expect(tree.member(withUserID: "dad")?.memberRole == .owner)
        #expect(tree.objectID.persistentStore == persistence.privateStore)
    }

    @Test func treeStopsAtTwentyOrnaments() {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Big Family", ownerID: nil, ownerName: nil, in: persistence)

        for i in 0..<TreeRules.maxOrnaments {
            #expect(tree.addOrnament(named: "Family \(i)", color: .red, in: persistence) != nil)
        }
        #expect(tree.addOrnament(named: "One too many", color: .blue, in: persistence) == nil)
        #expect(tree.familyOrnaments.map(\.position) == Array(0..<Int16(TreeRules.maxOrnaments)))
    }

    @Test func galleryGroupsByChristmasYearNewestFirst() throws {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Tree", ownerID: nil, ownerName: nil, in: persistence)
        let ornament = try #require(tree.addOrnament(named: "Sarah", color: .gold, in: persistence))

        for day in [date(2024, 12, 24), date(2025, 12, 25), date(2026, 1, 2), date(2025, 12, 20)] {
            let item = persistence.insert(MediaItem.self, alongside: ornament)
            item.setTakenAt(day, calendar: calendar())
            item.ornament = ornament
        }

        let sections = ornament.mediaByChristmasYear
        #expect(sections.map(\.year) == [2025, 2024])
        #expect(sections[0].items.count == 3)
        #expect(sections[0].items.first?.takenAt == date(2026, 1, 2))
    }

    @Test func permissions() throws {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Tree", ownerID: "dad", ownerName: "Dad", in: persistence)
        let sarahs = try #require(tree.addOrnament(named: "Sarah", color: .red, in: persistence))
        let jakes = try #require(tree.addOrnament(named: "Jake", color: .blue, in: persistence))

        func addMember(_ id: String, _ role: MemberRole, on ornament: Ornament?) {
            let member = persistence.insert(Member.self, alongside: tree)
            member.userID = id
            member.memberRole = role
            member.ornament = ornament
            member.tree = tree
        }
        addMember("sarah", .family, on: sarahs)
        addMember("you", .coOwner, on: nil)
        addMember("aunt", .viewer, on: nil)

        let owner = tree.permissions(forUserID: "dad", isOwner: true)
        #expect(owner.canDeleteTree && owner.canRemovePeople && owner.canEdit(jakes))

        let sarah = tree.permissions(forUserID: "sarah", isOwner: false)
        #expect(sarah.canEdit(sarahs))
        #expect(!sarah.canEdit(jakes))
        #expect(!sarah.canManageTree)

        let coOwner = tree.permissions(forUserID: "you", isOwner: false)
        #expect(coOwner.canManageTree && coOwner.canEdit(jakes))
        #expect(!coOwner.canRemovePeople && !coOwner.canDeleteTree)

        let viewer = tree.permissions(forUserID: "aunt", isOwner: false)
        #expect(viewer.isViewer)
        #expect(!viewer.canEdit(sarahs))
    }
}
