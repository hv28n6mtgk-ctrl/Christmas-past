import CoreData

// Who's on the tree: joining, roles, and the words the app uses to describe people.

extension Tree {
    var owner: Member? { allMembers.first { $0.memberRole == .owner } }

    /// For sentences like "stored in Dad's iCloud".
    var ownerName: String { owner?.displayName?.trimmed.nilIfEmpty ?? "the owner" }

    /// Puts this person on the tree: on an ornament (or the star), or "just looking" when `ornament` is nil.
    /// Someone who already joined (on another phone, or before reinstalling) is updated, not added twice.
    @discardableResult
    func join(
        userID: String,
        name: String,
        ornament: Ornament?,
        in persistence: PersistenceController = .shared
    ) -> Member {
        let member = member(withUserID: userID) ?? {
            let member = persistence.insert(Member.self, alongside: self)
            member.uuid = UUID()
            member.userID = userID
            member.joinedAt = Date()
            member.memberRole = .family
            member.tree = self
            return member
        }()
        member.displayName = name.trimmed.nilIfEmpty ?? member.displayName
        member.move(to: ornament)
        return member
    }

    /// Two rows for one person can appear if they joined on two phones at the same moment.
    /// Keeps the first one (and its ornament) and removes the rest. Each person tidies only their own rows.
    func removeDuplicateMembers(for userID: String) {
        let mine = allMembers.filter { $0.userID == userID }
        guard mine.count > 1, let context = managedObjectContext else { return }
        for extra in mine.dropFirst() {
            context.delete(extra)
        }
    }
}

extension Member {
    /// What everyone sees. Falls back politely if someone joined without a name.
    var name: String { displayName?.trimmed.nilIfEmpty ?? "Someone" }

    var initial: String { String(name.prefix(1)).uppercased() }

    var isJustLooking: Bool {
        ornament == nil && memberRole != .owner && memberRole != .coOwner
    }

    /// "On Sarah & Mike", "On the star", "Just looking".
    var placeText: String {
        if let ornament {
            return ornament.isStar ? "On the star" : "On \(ornament.name ?? "an ornament")"
        }
        return (memberRole == .owner || memberRole == .coOwner) ? "No ornament" : "Just looking"
    }

    /// Owner and co-owner can make anyone else a co-owner, and undo it.
    func setCoOwner(_ isCoOwner: Bool) {
        guard memberRole != .owner else { return }
        memberRole = isCoOwner ? .coOwner : (ornament == nil ? .viewer : .family)
    }

    /// Moves someone to an ornament, the star, or (nil) "just looking". Owner and co-owners keep their role.
    func move(to ornament: Ornament?) {
        self.ornament = ornament
        if memberRole != .owner && memberRole != .coOwner {
            memberRole = ornament == nil ? .viewer : .family
        }
    }

    /// "Make view-only": no ornament, can't add or delete. Also ends co-owner.
    func makeViewOnly() {
        guard memberRole != .owner else { return }
        ornament = nil
        memberRole = .viewer
    }
}

extension Ornament {
    /// Shown when picking your ornament: "Sarah is on this one", "No one yet".
    var peopleSummary: String {
        let names = people.map(\.name)
        switch names.count {
        case 0: return "No one yet"
        case 1: return "\(names[0]) is on this one"
        case 2: return "\(names[0]) and \(names[1]) are on this one"
        default: return "\(names[0]), \(names[1]) and \(names.count - 2) more are on this one"
        }
    }
}

/// The Family members screen's sections, in order.
struct MemberGroups {
    var owner: [Member] = []
    var coOwners: [Member] = []
    var onOrnaments: [Member] = []
    var justLooking: [Member] = []

    init(_ members: [Member]) {
        for member in members {
            switch member.memberRole {
            case .owner: owner.append(member)
            case .coOwner: coOwners.append(member)
            case .family, .viewer:
                if member.ornament == nil {
                    justLooking.append(member)
                } else {
                    onOrnaments.append(member)
                }
            }
        }
    }
}
