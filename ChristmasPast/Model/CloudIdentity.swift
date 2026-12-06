import CloudKit
import Foundation

/// Who is using the app, according to the iCloud account on the phone. No sign-up, no passwords.
enum CloudIdentity {
    private static var container: CKContainer {
        CKContainer(identifier: PersistenceController.containerIdentifier)
    }

    /// `.available` means signed into iCloud with iCloud allowed for Christmas Past.
    static func accountStatus() async -> CKAccountStatus {
        (try? await container.accountStatus()) ?? .couldNotDetermine
    }

    /// A stable ID for this person's Apple ID in our iCloud container. Same on all their devices
    /// and across reinstalls, so "this Apple ID = Sarah's ornament" survives a new phone.
    static func currentUserID() async throws -> String {
        try await container.userRecordID().recordName
    }
}

/// Remembers, per person per tree, that they've done the "Turn on the lights" reveal.
/// Stored in iCloud key-value storage so it follows them to a new phone or a reinstall.
enum RevealStore {
    private static var store: NSUbiquitousKeyValueStore { .default }

    private static func key(for treeID: UUID) -> String {
        "lightsOn.\(treeID.uuidString)"
    }

    static func hasTurnedOnLights(treeID: UUID) -> Bool {
        store.bool(forKey: key(for: treeID))
    }

    static func markLightsOn(treeID: UUID) {
        store.set(true, forKey: key(for: treeID))
        store.synchronize()
    }

    /// "Replay the lights" in Settings.
    static func replay(treeID: UUID) {
        store.removeObject(forKey: key(for: treeID))
        store.synchronize()
    }
}
