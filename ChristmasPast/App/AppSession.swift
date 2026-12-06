import CloudKit
import CoreData
import Observation

/// Who's using the app right now (their iCloud status and user ID), which tree is open,
/// and any invite that's on its way in.
@MainActor
@Observable
final class AppSession {
    static let shared = AppSession()

    /// nil until checked.
    var accountStatus: CKAccountStatus?
    /// Matches `Member.userID` for this person.
    var userID: String?

    /// The tree on screen, remembered between launches. (Most people only ever have one.)
    var currentTreeID: UUID? {
        didSet { UserDefaults.standard.set(currentTreeID?.uuidString, forKey: "currentTreeID") }
    }

    /// An invite link was opened and its tree is still arriving from iCloud.
    var pendingInvite: PendingInvite?
    /// The name iCloud gave us for this person when they accepted an invite, to fill in on the join screen.
    var suggestedName: String?

    /// Shown while leaving or deleting a tree, so nothing on screen is still using it.
    var removal: TreeRemoval?

    /// Something went wrong that the person should know about (an invite that didn't work, a failed leave).
    var problem: Problem?

    init() {
        currentTreeID = UserDefaults.standard.string(forKey: "currentTreeID").flatMap(UUID.init(uuidString:))
    }

    func refresh() async {
        #if DEBUG
        // Xcode previews set these up by hand and can't use iCloud.
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
        if DemoData.isEnabled {
            userID = DemoData.userID
            accountStatus = .available
            return
        }
        #endif
        let status = await CloudIdentity.accountStatus()
        // The ID first, so no screen sees "signed in" without knowing who.
        if status == .available {
            userID = try? await CloudIdentity.currentUserID()
        }
        accountStatus = status
    }

    // MARK: - Leaving and deleting

    /// Leaves the tree (everyone else) or deletes it (owner). The screen shows a spinner meanwhile.
    func remove(_ tree: Tree, deleting: Bool) {
        let persistence = PersistenceController.shared
        let objectID = tree.objectID
        let treeID = tree.uuid
        removal = TreeRemoval(treeName: tree.name ?? "the tree", isDeleting: deleting)

        Task {
            // Let the settings sheet finish closing first.
            try? await Task.sleep(for: .milliseconds(450))
            defer { removal = nil }
            guard let tree = try? persistence.container.viewContext.existingObject(with: objectID) as? Tree else { return }
            do {
                if deleting {
                    try await persistence.delete(tree)
                } else {
                    try await persistence.leave(tree, userID: userID)
                }
                if currentTreeID == treeID { currentTreeID = nil }
            } catch {
                problem = Problem(
                    title: deleting ? "Couldn't delete the tree" : "Couldn't leave the tree",
                    message: "Check that you're online, then try again."
                )
            }
        }
    }
}

struct PendingInvite: Equatable {
    var treeName: String?
    /// The shared tree's iCloud record, to spot it when it arrives.
    var rootRecordID: CKRecord.ID?
    /// Trees already on this phone before the invite, for spotting the new one if the record ID doesn't match.
    var knownTreeIDs: Set<UUID>
    /// iCloud has accepted the invite; the tree is downloading.
    var isAccepted = false
    var startedAt = Date()
}

struct TreeRemoval: Equatable {
    let treeName: String
    let isDeleting: Bool
}

struct Problem: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
}
