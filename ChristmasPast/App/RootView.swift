import CloudKit
import CoreData
import SwiftUI

/// Decides what to show: a spinner while checking iCloud, the sign-in help, the welcome screen,
/// an invite on its way in, "Which one is you?", or the tree.
struct RootView: View {
    @Environment(AppSession.self) private var session
    @FetchRequest(sortDescriptors: [SortDescriptor(\Tree.createdAt)]) private var trees: FetchedResults<Tree>

    private let persistence = PersistenceController.shared

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            content
        }
        .preferredColorScheme(.dark)
        .task { await session.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
            Task { await session.refresh() }
        }
        .onChange(of: invitedTree?.objectID) {
            // The invited tree has arrived: open it from now on.
            guard let tree = invitedTree else { return }
            session.currentTreeID = tree.uuid
            session.pendingInvite = nil
        }
        .alert(
            session.problem?.title ?? "",
            isPresented: Binding(get: { session.problem != nil }, set: { if !$0 { session.problem = nil } }),
            presenting: session.problem
        ) { _ in
            Button("OK") { session.problem = nil }
        } message: { problem in
            Text(problem.message)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let removal = session.removal {
            WaitingView(
                title: removal.isDeleting ? "Deleting \(removal.treeName)…" : "Leaving \(removal.treeName)…",
                detail: nil
            )
        } else {
            switch session.accountStatus {
            case nil:
                ProgressView().tint(Theme.cream)
            case .available?:
                if let tree = invitedTree ?? (session.pendingInvite == nil ? currentTree : nil) {
                    TreeGate(tree: tree)
                        .id(tree.objectID)
                } else if let invite = session.pendingInvite {
                    JoiningView(invite: invite, canCancel: !trees.isEmpty)
                } else {
                    WelcomeView()
                }
            default:
                ICloudNeededView()
            }
        }
    }

    /// The tree to open: the one picked last time, or the first one.
    private var currentTree: Tree? {
        trees.first { $0.uuid != nil && $0.uuid == session.currentTreeID } ?? trees.first
    }

    /// The tree from the invite link being opened, once it has arrived from iCloud.
    private var invitedTree: Tree? {
        guard let invite = session.pendingInvite else { return nil }
        if let rootID = invite.rootRecordID,
           let match = trees.first(where: { persistence.container.recordID(for: $0.objectID) == rootID }) {
            return match
        }
        // Fallback: a shared tree that wasn't here before the invite.
        guard invite.isAccepted else { return nil }
        return trees.first { tree in
            persistence.isInSharedStore(tree) && !(tree.uuid.map(invite.knownTreeIDs.contains) ?? true)
        }
    }
}

/// Someone who opened an invite but hasn't picked their ornament yet sees "Which one is you?".
/// Everyone else sees the tree.
private struct TreeGate: View {
    @ObservedObject var tree: Tree
    @Environment(AppSession.self) private var session

    private var needsToJoin: Bool {
        let persistence = PersistenceController.shared
        guard !persistence.isOwner(of: tree) else { return false }
        guard let userID = session.userID else { return true }
        return tree.member(withUserID: userID) == nil
    }

    var body: some View {
        if needsToJoin {
            JoinView(tree: tree)
                .transition(.opacity)
        } else {
            NavigationStack {
                TreeScreen(tree: tree)
                    .navigationDestination(for: Ornament.self) { OrnamentScreen(ornament: $0) }
            }
            .transition(.opacity)
            .onDisappear { SongPlayer.shared.close() }
        }
    }
}

/// "Bringing in Our Christmas Tree…" while an accepted invite downloads.
private struct JoiningView: View {
    let invite: PendingInvite
    let canCancel: Bool
    @Environment(AppSession.self) private var session

    var body: some View {
        TimelineView(.periodic(from: invite.startedAt, by: 5)) { context in
            let slow = context.date.timeIntervalSince(invite.startedAt) > 20
            WaitingView(
                title: invite.isAccepted
                    ? "Bringing in \(invite.treeName ?? "the tree")…"
                    : "Opening your invite…",
                detail: slow ? "This can take a minute on a slow connection." : nil
            )
            .overlay(alignment: .bottom) {
                if canCancel && slow {
                    Button("Cancel") { session.pendingInvite = nil }
                        .foregroundStyle(Theme.mist)
                        .padding(.bottom, 24)
                }
            }
        }
    }
}

private struct WaitingView: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(spacing: 18) {
            ProgressView().tint(Theme.cream).controlSize(.large)
            Text(title)
                .font(.system(size: 21, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.cream)
                .multilineTextAlignment(.center)
            if let detail {
                Text(detail)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.mist)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: 440)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// First open: create a tree, or wait for an invite link. (Placeholder look; replaced by the designed welcome.)
private struct WelcomeView: View {
    @State private var creating = false

    var body: some View {
        VStack(spacing: 16) {
            MiniTreeIcon(size: 72)
            Text("Christmas Past")
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .padding(.top, 8)
            Text("Your family's photo tree")
                .foregroundStyle(Theme.mist)
            Button { creating = true } label: {
                Text("Create a Tree")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Theme.starGold, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.top, 24)
            Text("Joining a tree? Open the invite link you were sent, or scan its code with the Camera.")
                .font(.footnote)
                .foregroundStyle(Theme.mist)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: 440)  // on an iPad, not stretched across the screen
        .foregroundStyle(Theme.cream)
        .padding(24)
        .sheet(isPresented: $creating) {
            CreateTreeSheet()
        }
    }
}

/// The owner's name (so the family sees "Dad is on this one") and the tree's name.
private struct CreateTreeSheet: View {
    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var yourName = ""
    @State private var treeName = "Our Christmas Tree"
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 22) {
                LabeledField(
                    title: "Your name",
                    hint: "What the family calls you, like \u{201C}Dad\u{201D}",
                    placeholder: "Dad",
                    text: $yourName
                )
                .focused($focused)
                LabeledField(title: "Tree name", hint: nil, placeholder: "Our Christmas Tree", text: $treeName)
                Spacer()
                Button(action: create) {
                    Text("Create the Tree")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.headerText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.navyButton, in: RoundedRectangle(cornerRadius: 14))
                }
                .disabled(yourName.trimmed.isEmpty)
                .opacity(yourName.trimmed.isEmpty ? 0.5 : 1)
            }
            .padding(20)
            .foregroundStyle(Theme.ink)
            .background(Theme.page.ignoresSafeArea())
            .navigationTitle("New Tree")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { focused = true }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
    }

    private func create() {
        let tree = Tree.create(
            named: treeName.trimmed.nilIfEmpty ?? "Our Christmas Tree",
            ownerID: session.userID,
            ownerName: yourName.trimmed
        )
        PersistenceController.shared.save()
        session.currentTreeID = tree.uuid
        dismiss()
    }
}

/// A title, an optional hint, and a cream text field.
struct LabeledField: View {
    let title: String
    let hint: String?
    let placeholder: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold))
                if let hint {
                    Text(hint).font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
            }
            TextField(placeholder, text: $text)
                .font(.system(size: 16))
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.fieldBorder))
        }
    }
}

private struct ICloudNeededView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "icloud.slash").font(.largeTitle)
            Text("Sign in to iCloud").font(.title2.weight(.semibold))
            Text("Christmas Past keeps your family's photos in iCloud. Open Settings, tap your name, and sign in. Then make sure iCloud is turned on for Christmas Past.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.mist)
        }
        .frame(maxWidth: 440)
        .foregroundStyle(Theme.cream)
        .padding(24)
    }
}

#Preview("Tree") {
    let persistence = PersistenceController(inMemory: true)
    #if DEBUG
    DemoData.seed(into: persistence, ornaments: 8)
    #endif
    let session = AppSession()
    session.accountStatus = .available
    session.userID = "demo-you"
    return RootView()
        .environment(\.managedObjectContext, persistence.container.viewContext)
        .environment(session)
}
