import CoreData
import SwiftUI

/// Settings → Family members: the owner, co-owners, who's on each ornament, and who's just looking.
/// Owner and co-owners tap a person to change their role or ornament. From the approved Members mockup.
struct MembersView: View {
    @ObservedObject var tree: Tree
    @FetchRequest private var members: FetchedResults<Member>
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Member?

    private let persistence = PersistenceController.shared

    init(tree: Tree) {
        self.tree = tree
        _members = FetchRequest(
            sortDescriptors: [SortDescriptor(\Member.joinedAt)],
            predicate: NSPredicate(format: "tree == %@", tree),
            animation: .default
        )
    }

    private var permissions: TreePermissions {
        tree.permissions(forUserID: session.userID, isOwner: persistence.isOwner(of: tree))
    }

    private var groups: MemberGroups { MemberGroups(Array(members)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                            .background(Theme.placeholder, in: Circle())
                    }
                    .accessibilityLabel("Back")
                    .clearOfWindowControls()
                    Spacer()
                }
                .overlay {
                    Text("Family members")
                        .font(.system(size: 22, weight: .semibold, design: .serif))
                        .accessibilityAddTraits(.isHeader)
                }

                group("Owner", groups.owner, note: "The tree\u{2019}s photos and videos are stored in \(tree.ownerName)\u{2019}s iCloud.")
                group("Co-owners", groups.coOwners, note: "Co-owners can do everything the owner can, except remove people or delete the tree.")
                group("On ornaments", groups.onOrnaments.sorted(by: Self.ornamentOrder), note: nil)
                group("Just looking", groups.justLooking, note: "They can open every ornament and the star, but can\u{2019}t add or delete anything.")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.page.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.colorScheme, .light)
        .sheet(item: $selected) { member in
            PersonSheet(member: member, tree: tree, permissions: permissions, isMe: member.userID == session.userID)
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ people: [Member], note: String?) -> some View {
        if !people.isEmpty {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.72)
                .foregroundStyle(Theme.brown)
                .padding(.horizontal, 4)
                .padding(.top, 24)
                .padding(.bottom, 8)
            VStack(spacing: 0) {
                ForEach(Array(people.enumerated()), id: \.element.objectID) { index, member in
                    MemberRow(
                        member: member,
                        isMe: member.userID == session.userID,
                        canManage: !actions(for: member).isEmpty
                    ) { selected = member }
                    if index < people.count - 1 {
                        Theme.rowDivider.frame(height: 1)
                    }
                }
            }
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))
            if let note {
                Text(note)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .lineSpacing(2)
                    .padding(.horizontal, 4)
                    .padding(.top, 8)
            }
        }
    }

    private func actions(for member: Member) -> [PersonAction] {
        PersonAction.available(for: member, permissions: permissions, isMe: member.userID == session.userID)
    }

    /// The star first, then ornaments in the order they hang on the tree.
    private static func ornamentOrder(_ a: Member, _ b: Member) -> Bool {
        func rank(_ member: Member) -> Int {
            guard let ornament = member.ornament else { return Int.max }
            return ornament.isStar ? -1 : Int(ornament.position)
        }
        if rank(a) != rank(b) { return rank(a) < rank(b) }
        return (a.joinedAt ?? .distantPast) < (b.joinedAt ?? .distantPast)
    }
}

private struct MemberRow: View {
    @ObservedObject var member: Member
    let isMe: Bool
    let canManage: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(member.initial)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(member.avatarColor, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(isMe ? "You" : member.name)
                        .font(.system(size: 15, weight: .semibold))
                    Text(member.rowSubtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 8)
                if member.memberRole == .owner {
                    RoleBadge(text: "Owner", background: Color(hex: 0xF3E3B8), foreground: Color(hex: 0x5C3F0E))
                } else if member.memberRole == .coOwner {
                    RoleBadge(text: "Co-owner", background: Color(hex: 0xDCE3EE), foreground: Theme.navyButton)
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(canManage)  // not .disabled: that would grey out the names
        .accessibilityLabel(canManage ? "Manage \(isMe ? "yourself" : member.name)" : member.name)
        .accessibilityValue(member.rowSubtitle)
    }
}

private struct RoleBadge: View {
    let text: String
    let background: Color
    let foreground: Color

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(background, in: Capsule())
    }
}

// MARK: - One person

enum PersonAction: Hashable {
    case makeCoOwner, removeCoOwner, changeOrnament, giveOrnament, makeViewOnly, remove

    /// What the person looking (owner or co-owner) can do to `member`. Family and viewers can't change anyone.
    static func available(for member: Member, permissions: TreePermissions, isMe: Bool) -> [PersonAction] {
        guard permissions.canManageTree else { return [] }
        let placeAction: PersonAction = member.ornament == nil ? .giveOrnament : .changeOrnament
        if member.memberRole == .owner || isMe {
            return [placeAction]
        }
        var actions: [PersonAction] = [member.memberRole == .coOwner ? .removeCoOwner : .makeCoOwner, placeAction]
        if member.ornament != nil || member.memberRole == .coOwner {
            actions.append(.makeViewOnly)
        }
        actions.append(.remove)
        return actions
    }

    var title: String {
        switch self {
        case .makeCoOwner: "Make co-owner"
        case .removeCoOwner: "Remove as co-owner"
        case .changeOrnament: "Change ornament"
        case .giveOrnament: "Give them an ornament"
        case .makeViewOnly: "Make view-only"
        case .remove: "Remove from tree"
        }
    }
}

/// Tap a person: their name, where they are, and what you can change. Bottom sheet from the mockup.
private struct PersonSheet: View {
    @ObservedObject var member: Member
    let tree: Tree
    let permissions: TreePermissions
    let isMe: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSession.self) private var session

    @State private var moving = false
    @State private var confirmingRemove = false
    @State private var isWorking = false

    private var actions: [PersonAction] {
        PersonAction.available(for: member, permissions: permissions, isMe: isMe)
    }

    private var subtitle: String {
        member.memberRole == .coOwner ? "\(member.rowSubtitle) · Co-owner" : member.rowSubtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isMe ? "You" : member.name)
                .font(.system(size: 22, weight: .semibold, design: .serif))
                .padding(.horizontal, 4)
            Text(subtitle)
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 4)
                .padding(.top, 4)
                .padding(.bottom, 14)

            VStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.element) { index, action in
                    let disabled = action == .remove && !permissions.canRemovePeople
                    Button { perform(action) } label: {
                        HStack {
                            Text(action.title)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(disabled ? Theme.disabledText : (action == .remove ? Color(hex: 0xB3261E) : Theme.ink))
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(disabled || isWorking)
                    if index < actions.count - 1 {
                        Theme.rowDivider.frame(height: 1)
                    }
                }
            }
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))

            if actions.contains(.remove) && !permissions.canRemovePeople {
                Text("Only \(tree.ownerName) can remove people, because the tree lives in \(tree.ownerName)\u{2019}s iCloud.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 4)
                    .padding(.top, 8)
            }

            Button { dismiss() } label: {
                Group {
                    if isWorking {
                        ProgressView().tint(Theme.headerText)
                    } else {
                        Text("Done")
                    }
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.headerText)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Theme.navyButton, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.top, 14)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 16)
        .padding(.top, 22)
        .padding(.bottom, 8)
        .fittedSheet()
        .presentationBackground(Theme.page)
        .presentationCornerRadius(24)
        .environment(\.colorScheme, .light)
        .sheet(isPresented: $moving) {
            MoveMemberSheet(member: member, tree: tree, isMe: isMe) { dismiss() }
        }
        .confirmationDialog(
            "Remove \(member.name) from the tree?",
            isPresented: $confirmingRemove,
            titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) { Task { await remove() } }
        } message: {
            Text("They\u{2019}ll no longer see the tree. Photos they added stay.")
        }
    }

    private func perform(_ action: PersonAction) {
        switch action {
        case .makeCoOwner:
            member.setCoOwner(true)
        case .removeCoOwner:
            member.setCoOwner(false)
        case .makeViewOnly:
            member.makeViewOnly()
        case .changeOrnament, .giveOrnament:
            moving = true
            return
        case .remove:
            confirmingRemove = true
            return
        }
        PersistenceController.shared.save()
        dismiss()
    }

    private func remove() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await PersistenceController.shared.remove(member, from: tree)
            dismiss()
        } catch {
            session.problem = Problem(title: "Couldn't remove \(member.name)", message: "Check that you're online, then try again.")
        }
    }
}

/// "Change ornament": the same list as the join screen.
private struct MoveMemberSheet: View {
    let member: Member
    let tree: Tree
    let isMe: Bool
    let onDone: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var choice: OrnamentChoice?

    init(member: Member, tree: Tree, isMe: Bool, onDone: @escaping () -> Void) {
        self.member = member
        self.tree = tree
        self.isMe = isMe
        self.onDone = onDone
        _choice = State(initialValue: member.ornament.map(OrnamentChoice.ornament) ?? .justLooking)
    }

    private var keepsRole: Bool { member.memberRole == .owner || member.memberRole == .coOwner }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    OrnamentChoiceRows(tree: tree, choice: $choice)
                    OrDivider().padding(.vertical, 12)
                    JustLookingRow(
                        title: keepsRole ? "No ornament" : "Just looking",
                        subtitle: keepsRole ? "Not on any ornament" : "See everything, without an ornament",
                        isSelected: choice == .justLooking
                    ) { choice = .justLooking }
                }
                .padding(20)
            }
            .background(Theme.page.ignoresSafeArea())
            .navigationTitle(isMe ? "Your Ornament" : "Where\u{2019}s \(member.name)?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).fontWeight(.semibold)
                }
            }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
    }

    private func save() {
        member.move(to: choice?.ornament)
        PersistenceController.shared.save()
        dismiss()
        onDone()
    }
}

// MARK: - Helpers

private extension Member {
    var avatarColor: Color {
        guard let ornament else { return memberRole == .owner || memberRole == .coOwner ? Theme.brown : Theme.lookingAvatar }
        return ornament.isStar ? OrnamentColor.gold.avatarColor : ornament.ornamentColor.avatarColor
    }

    /// "Created the tree · On the star", "On Sarah & Mike", "Just looking".
    var rowSubtitle: String {
        guard memberRole == .owner else { return placeText }
        return ornament == nil ? "Created the tree" : "Created the tree · \(placeText)"
    }
}

private extension View {
    /// A bottom sheet exactly as tall as what's in it.
    func fittedSheet() -> some View {
        modifier(FittedSheet())
    }
}

private struct FittedSheet: ViewModifier {
    @State private var height: CGFloat = 360

    func body(content: Content) -> some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .presentationDetents([.height(height)])
    }
}
