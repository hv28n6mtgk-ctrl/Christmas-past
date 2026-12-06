import CoreData

// Friendly accessors on top of the Core Data classes Xcode generates from ChristmasPast.xcdatamodeld.
// Core Data stores enums as strings so iCloud can sync them; these wrap them in Swift types.

enum TreeRules {
    static let maxOrnaments = 20
    static let maxVideoSeconds: Double = 120
}

enum LightsStyle: String, CaseIterable {
    case warm, multicolor
}

enum TreeStyle: String, CaseIterable {
    case classic, snowDusted
}

enum MediaKind: String {
    case photo, video
}

/// The owner is whoever created the tree (it lives in their private store), so it isn't stored as a role
/// for permission checks. `owner` is still recorded on their Member row for the family members list.
enum MemberRole: String {
    case owner, coOwner, family, viewer
}

enum OrnamentColor: String, CaseIterable, Identifiable {
    case red, gold, silver, green, blue, purple
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

// MARK: - Tree

extension Tree {
    var lightsStyle: LightsStyle {
        get { LightsStyle(rawValue: lights ?? "") ?? .warm }
        set { lights = newValue.rawValue }
    }

    var treeStyle: TreeStyle {
        get { TreeStyle(rawValue: style ?? "") ?? .classic }
        set { style = newValue.rawValue }
    }

    var allOrnaments: [Ornament] {
        Array((ornaments as? Set<Ornament>) ?? [])
    }

    /// Family ornaments in hook order (the star is separate).
    var familyOrnaments: [Ornament] {
        allOrnaments.filter { !$0.isStar }.sorted { $0.position < $1.position }
    }

    var star: Ornament? {
        allOrnaments.first { $0.isStar }
    }

    var allMembers: [Member] {
        ((members as? Set<Member>) ?? []).sorted { ($0.joinedAt ?? .distantPast) < ($1.joinedAt ?? .distantPast) }
    }

    var canAddOrnament: Bool {
        familyOrnaments.count < TreeRules.maxOrnaments
    }

    func member(withUserID userID: String) -> Member? {
        allMembers.first { $0.userID == userID }
    }

    /// Creates a new tree, with its star, in the creator's private store.
    @discardableResult
    static func create(
        named name: String,
        ownerID: String?,
        ownerName: String?,
        in persistence: PersistenceController = .shared
    ) -> Tree {
        let context = persistence.container.viewContext
        let tree = Tree(context: context)
        if let store = persistence.privateStore {
            context.assign(tree, to: store)
        }
        tree.uuid = UUID()
        tree.name = name
        tree.createdAt = Date()

        let star = persistence.insert(Ornament.self, alongside: tree)
        star.uuid = UUID()
        star.isStar = true
        star.name = "The Star"
        star.ornamentColor = .gold
        star.createdAt = Date()
        star.tree = tree

        let owner = persistence.insert(Member.self, alongside: tree)
        owner.uuid = UUID()
        owner.userID = ownerID
        owner.displayName = ownerName
        owner.memberRole = .owner
        owner.joinedAt = Date()
        owner.tree = tree

        return tree
    }

    /// Adds a family ornament on the next free hook. Returns nil if the tree already has 20.
    @discardableResult
    func addOrnament(
        named name: String,
        color: OrnamentColor,
        in persistence: PersistenceController = .shared
    ) -> Ornament? {
        guard canAddOrnament else { return nil }
        let ornament = persistence.insert(Ornament.self, alongside: self)
        ornament.uuid = UUID()
        ornament.name = name
        ornament.ornamentColor = color
        ornament.position = (familyOrnaments.map(\.position).max() ?? -1) + 1
        ornament.createdAt = Date()
        ornament.tree = self
        return ornament
    }

    /// Moves ornaments to a new place in the hook order (from a list's drag to reorder).
    func moveOrnaments(fromOffsets source: IndexSet, toOffset destination: Int) {
        let list = familyOrnaments
        let moving = source.compactMap { list.indices.contains($0) ? list[$0] : nil }
        var reordered = list.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        let insertAt = destination - source.filter { $0 < destination }.count
        reordered.insert(contentsOf: moving, at: min(max(insertAt, 0), reordered.count))
        renumber(reordered)
    }

    /// Deletes a family ornament with all its photos and videos. The people on it stay, just looking
    /// (owner and co-owners keep their role). The others close up the gap.
    func deleteOrnament(_ ornament: Ornament) {
        guard !ornament.isStar, let context = ornament.managedObjectContext else { return }
        for person in ornament.people {
            person.move(to: nil)
        }
        let remaining = familyOrnaments.filter { $0 != ornament }
        context.delete(ornament)
        renumber(remaining)
    }

    /// Hooks 0, 1, 2… in this order. Only changed ones are touched, so iCloud sends as little as possible.
    private func renumber(_ ornaments: [Ornament]) {
        for (index, ornament) in ornaments.enumerated() where ornament.position != Int16(index) {
            ornament.position = Int16(index)
        }
    }

    /// What a given person may do on this tree. `isOwner` is true on the phone that created it.
    func permissions(forUserID userID: String?, isOwner: Bool) -> TreePermissions {
        TreePermissions(isOwner: isOwner, me: userID.flatMap { member(withUserID: $0) })
    }
}

// MARK: - Ornament

extension Ornament {
    var ornamentColor: OrnamentColor {
        get { OrnamentColor(rawValue: color ?? "") ?? .red }
        set { color = newValue.rawValue }
    }

    var allMedia: [MediaItem] {
        Array((media as? Set<MediaItem>) ?? [])
    }

    var people: [Member] {
        ((members as? Set<Member>) ?? []).sorted { ($0.joinedAt ?? .distantPast) < ($1.joinedAt ?? .distantPast) }
    }

    /// Gallery sections, newest Christmas first; newest photo first within a year.
    var mediaByChristmasYear: [(year: Int, items: [MediaItem])] {
        Dictionary(grouping: allMedia) { Int($0.christmasYear) }
            .map { year, items in
                (year, items.sorted { ($0.takenAt ?? .distantPast) > ($1.takenAt ?? .distantPast) })
            }
            .sorted { $0.year > $1.year }
    }

    var coverItem: MediaItem? {
        if let coverMediaID, let chosen = allMedia.first(where: { $0.uuid == coverMediaID }) {
            return chosen
        }
        return allMedia.max { ($0.takenAt ?? .distantPast) < ($1.takenAt ?? .distantPast) }
    }
}

// MARK: - Media

extension MediaItem {
    var mediaKind: MediaKind {
        get { MediaKind(rawValue: kind ?? "") ?? .photo }
        set { kind = newValue.rawValue }
    }

    /// Sets when the photo was taken and files it under the matching Christmas.
    func setTakenAt(_ date: Date, calendar: Calendar = .current) {
        takenAt = date
        christmasYear = Int16(Self.christmasYear(for: date, calendar: calendar))
    }

    /// Which Christmas a photo belongs to. Photos from Jan 1–6 count as the Christmas just past
    /// (the holidays run into the new year). Everything else uses the calendar year.
    /// Anyone who can edit the ornament can still change the year by hand.
    static func christmasYear(for date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return 0 }
        return (month == 1 && day <= 6) ? year - 1 : year
    }
}

// MARK: - Members and permissions

extension Member {
    var memberRole: MemberRole {
        get { MemberRole(rawValue: role ?? "") ?? .family }
        set { role = newValue.rawValue }
    }
}

/// iCloud sharing only knows "owner" and "can edit". Everything finer is checked here.
struct TreePermissions {
    let isOwner: Bool
    let me: Member?

    var isCoOwner: Bool { me?.memberRole == .coOwner }
    var isViewer: Bool { !isOwner && !isCoOwner && (me == nil || me?.memberRole == .viewer) }

    /// Add, rename, reorder and delete ornaments; edit any ornament; invite; tree settings; make co-owners.
    var canManageTree: Bool { isOwner || isCoOwner }

    /// Only the true owner can do these (iCloud enforces it too).
    var canRemovePeople: Bool { isOwner }
    var canDeleteTree: Bool { isOwner }

    /// Add or delete photos, change the song, message and cover.
    func canEdit(_ ornament: Ornament) -> Bool {
        if canManageTree { return true }
        guard let me, me.memberRole != .viewer else { return false }
        return me.ornament == ornament
    }
}
