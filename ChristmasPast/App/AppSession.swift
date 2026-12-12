import CloudKit
import CoreData
import Observation
import os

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
        didSet { defaults.set(currentTreeID?.uuidString, forKey: "currentTreeID") }
    }

    /// An invite link was opened and its tree is still arriving from iCloud.
    var pendingInvite: PendingInvite?
    /// The name iCloud gave us for this person when they accepted an invite, to fill in on the join screen.
    var suggestedName: String?

    /// Shown while leaving or deleting a tree, so nothing on screen is still using it.
    var removal: TreeRemoval?

    /// Something went wrong that the person should know about (an invite that didn't work, a failed leave).
    var problem: Problem?

    private let defaults: UserDefaults
    /// The last `userID` iCloud gave us, so being offline doesn't turn someone back into a stranger.
    private static let userIDKey = "lastUserID"
    private static let log = Logger(subsystem: "com.ChristmasPast.app", category: "session")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        currentTreeID = defaults.string(forKey: "currentTreeID").flatMap(UUID.init(uuidString:))
        userID = defaults.string(forKey: Self.userIDKey)
    }

    /// Checks who's using the app: at launch, and whenever iOS says the iCloud account changed.
    ///
    /// Either check can fail for a moment (no signal, iCloud busy). That must not change the screen:
    /// without a `userID`, someone who just joined would be asked "Which one is you?" all over again,
    /// and leaving the screen loses the ornament and name they were in the middle of picking.
    func refresh(
        status checkStatus: () async -> CKAccountStatus = CloudIdentity.accountStatus,
        userID lookUpUserID: () async throws -> String = CloudIdentity.currentUserID,
        retryDelay: Duration = .seconds(1)
    ) async {
        #if DEBUG
        // Xcode previews set these up by hand and can't use iCloud.
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
        if DemoData.isEnabled {
            userID = DemoData.userID
            accountStatus = .available
            return
        }
        #endif
        var status = await checkStatus()
        var triesLeft = 2
        while triesLeft > 0, status.isPassing || (status != .available && accountStatus == .available) {
            Self.log.notice("iCloud status \(status.rawValue), checking again")
            try? await Task.sleep(for: retryDelay)
            status = await checkStatus()
            triesLeft -= 1
        }

        switch status {
        case .available:
            // The ID first, so no screen sees "signed in" without knowing who.
            await refreshUserID(lookUpUserID, retryDelay: retryDelay)
            accountStatus = .available
        case .noAccount, .restricted:
            userID = nil
            defaults.removeObject(forKey: Self.userIDKey)
            accountStatus = status
        default:
            // iCloud can't say right now. Someone already using the app carries on.
            if accountStatus != .available { accountStatus = status }
        }
    }

    /// Keeps the ID we already have if iCloud can't be reached. Tries again only when there isn't one.
    private func refreshUserID(_ lookUp: () async throws -> String, retryDelay: Duration) async {
        for attempt in 1...3 {
            do {
                let id = try await lookUp()
                userID = id
                defaults.set(id, forKey: Self.userIDKey)
                return
            } catch {
                Self.log.error("User ID lookup \(attempt) failed: \(error)")
                guard userID == nil, attempt < 3 else { return }
                try? await Task.sleep(for: retryDelay)
            }
        }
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
    /// A shared tree has an iCloud zone to itself. Its name spots the tree even if it was already on this phone
    /// (someone tapped the link twice, or the owner tapped their own).
    var zoneName: String?
    /// Trees already on this phone before the invite, for spotting the new one if the record ID doesn't match.
    var knownTreeIDs: Set<UUID>
    /// iCloud has accepted the invite; the tree is downloading.
    var isAccepted = false
    var startedAt = Date()

    /// Whether an iCloud record belongs to the tree this invite is for.
    func matches(_ recordID: CKRecord.ID?) -> Bool {
        guard let recordID else { return false }
        return recordID == rootRecordID || recordID.zoneID.zoneName == zoneName
    }
}

private extension CKAccountStatus {
    /// iCloud couldn't answer just now, as opposed to "not signed in".
    var isPassing: Bool { self == .couldNotDetermine || self == .temporarilyUnavailable }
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
