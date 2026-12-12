import CloudKit
import CoreData

/// Inviting family, leaving a tree, removing people and deleting a tree.
///
/// How it works: the owner shares the whole tree with one iCloud link that lets anyone who opens it edit.
/// Who may edit what (co-owners, "only your own ornament", "just looking") is checked in the app,
/// using each person's `Member` row.
extension PersistenceController {
    enum SharingError: LocalizedError {
        case noLinkYet
        case notSignedIn

        var errorDescription: String? {
            switch self {
            case .noLinkYet: "The invite link hasn't been made yet. Ask the tree's owner to tap Invite Family first."
            case .notSignedIn: "Sign in to iCloud in Settings, then try again."
            }
        }
    }

    /// Demo, previews and tests run on an in-memory store with no iCloud behind it.
    var isLocalOnly: Bool {
        privateStore?.type == NSInMemoryStoreType
    }

    /// The owner is whoever created the tree, so it lives in their own iCloud (their private store).
    func isOwner(of tree: Tree) -> Bool {
        #if DEBUG
        if DemoData.isGuest { return false }
        #endif
        return !isInSharedStore(tree)
    }

    // MARK: - The invite link

    /// The iCloud share for a tree, if it has been shared yet. Works for the owner and for people who joined.
    func existingShare(for tree: Tree) -> CKShare? {
        guard !isLocalOnly else { return nil }
        return (try? container.fetchShares(matching: [tree.objectID]))?[tree.objectID]
    }

    /// The tree's one invite link. The owner's phone makes it the first time; after that anyone
    /// who can invite (owner, co-owners) gets the same link.
    func inviteURL(for tree: Tree, thumbnail: Data?) async throws -> URL {
        #if DEBUG
        if isLocalOnly { return URL(string: "https://www.icloud.com/share/0DemoInviteLink_ChristmasPast")! }
        #endif
        if let url = existingShare(for: tree)?.url {
            return url
        }
        guard isOwner(of: tree) else { throw SharingError.noLinkYet }
        let share = try await share(tree, thumbnail: thumbnail)
        guard let url = share.url else { throw SharingError.noLinkYet }
        return url
    }

    /// Shares the tree (or returns its existing share). Anyone with the link can join and edit.
    private func share(_ tree: Tree, thumbnail: Data?) async throws -> CKShare {
        if let share = existingShare(for: tree) {
            return share
        }
        let (_, share, _) = try await container.share([tree], to: nil)
        share[CKShare.SystemFieldKey.title] = tree.name
        if let thumbnail {
            share[CKShare.SystemFieldKey.thumbnailImageData] = thumbnail
        }
        share.publicPermission = .readWrite
        guard let store = tree.objectID.persistentStore else { return share }
        return try await container.persistUpdatedShare(share, in: store)
    }

    /// Keeps the name in the invite's link preview in step after the tree is renamed.
    func updateShareTitle(for tree: Tree) async {
        guard isOwner(of: tree), let share = existingShare(for: tree),
              let store = tree.objectID.persistentStore,
              share[CKShare.SystemFieldKey.title] as? String != tree.name else { return }
        share[CKShare.SystemFieldKey.title] = tree.name
        _ = try? await container.persistUpdatedShare(share, in: store)
    }

    // MARK: - Removing and leaving

    /// Owner only: takes someone off the tree. They lose access to it in iCloud.
    /// Photos they added stay. (Anyone who still has the invite link could join again.)
    @MainActor
    func remove(_ member: Member, from tree: Tree) async throws {
        guard let userID = member.userID else {
            member.managedObjectContext?.delete(member)
            save()
            return
        }
        if isOwner(of: tree), let share = existingShare(for: tree), let store = tree.objectID.persistentStore,
           let participant = share.participants.first(where: {
               $0.role != .owner && $0.userIdentity.userRecordID?.recordName == userID
           }) {
            share.removeParticipant(participant)
            _ = try await container.persistUpdatedShare(share, in: store)
        }
        for row in tree.allMembers where row.userID == userID && row.memberRole != .owner {
            row.managedObjectContext?.delete(row)
        }
        save()
    }

    /// Everyone but the owner: takes you off the tree and removes it from this iPhone (and your other devices).
    /// The tree and its photos stay for everyone else.
    @MainActor
    func leave(_ tree: Tree, userID: String?) async throws {
        let context = container.viewContext
        for row in tree.allMembers where row.userID == userID && row.memberRole != .owner {
            context.delete(row)
        }

        guard !isLocalOnly, isInSharedStore(tree), let sharedStore else {
            // The demo tree has no iCloud behind it: just take it off this phone.
            context.delete(tree)
            save()
            return
        }

        let zoneID = container.recordID(for: tree.objectID)?.zoneID
        let objectIDs = tree.everyObjectID
        let savedAt = Date()
        save()
        // Let iCloud hear that you left (so your name leaves everyone's member list) before letting go.
        await waitForUpload(after: savedAt, timeout: .seconds(10))
        guard let zoneID else { return }
        // Leaving the shared zone ends your part in the share and clears the tree off this device.
        _ = try await container.purgeObjectsAndRecordsInZone(with: zoneID, in: sharedStore)
        mergeDeletions(objectIDs)
    }

    /// Owner only: deletes the tree, its ornaments, photos and videos, for everyone.
    @MainActor
    func delete(_ tree: Tree) async throws {
        let context = container.viewContext
        let zoneID = existingShare(for: tree) == nil ? nil : container.recordID(for: tree.objectID)?.zoneID
        context.delete(tree)
        save()
        // A shared tree has its own iCloud zone (with the invite link in it). Removing the zone ends the
        // share, so it disappears from everyone's phones.
        if let zoneID, let privateStore {
            _ = try? await container.purgeObjectsAndRecordsInZone(with: zoneID, in: privateStore)
        }
    }

    // MARK: - Helpers

    /// Waits until iCloud has finished an upload that started after `date`, or until the timeout.
    private func waitForUpload(after date: Date, timeout: Duration) async {
        let container = container
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                let events = NotificationCenter.default.notifications(
                    named: NSPersistentCloudKitContainer.eventChangedNotification, object: container
                )
                for await note in events {
                    guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                            as? NSPersistentCloudKitContainer.Event else { continue }
                    if event.type == .export, event.endDate != nil, event.startDate >= date { return }
                }
            }
            group.addTask { try? await Task.sleep(for: timeout) }
            await group.next()
            group.cancelAll()
        }
    }

    /// Purging a zone deletes straight from the store; this tells the screens those objects are gone.
    private func mergeDeletions(_ objectIDs: [NSManagedObjectID]) {
        NSManagedObjectContext.mergeChanges(
            fromRemoteContextSave: [NSDeletedObjectsKey: objectIDs],
            into: [container.viewContext]
        )
    }
}

private extension Tree {
    /// The tree and everything hanging on it.
    var everyObjectID: [NSManagedObjectID] {
        var ids = [objectID]
        ids += allMembers.map(\.objectID)
        for ornament in allOrnaments {
            ids.append(ornament.objectID)
            for item in ornament.allMedia {
                ids.append(item.objectID)
                if let file = item.file { ids.append(file.objectID) }
            }
        }
        return ids
    }
}
