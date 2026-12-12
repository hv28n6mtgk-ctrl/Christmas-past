import CloudKit
import CoreData
import UIKit
import os

/// Plain UIKit delegates, needed only so iOS can hand us iCloud share invitations.
/// When someone taps a Christmas Past invite link, iOS calls the scene delegate with the share's metadata.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// The app was launched by tapping an invite link.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            InviteAcceptor.accept(metadata)
        }
    }

    /// The app was already running when an invite link was tapped.
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        InviteAcceptor.accept(cloudKitShareMetadata)
    }
}

/// Accepts an invite link and keeps the app posted while the tree comes in from iCloud.
enum InviteAcceptor {
    private static let log = Logger(subsystem: "com.ChristmasPast.app", category: "invite")

    static func accept(_ metadata: CKShare.Metadata) {
        Task { @MainActor in
            await accept(metadata, session: .shared, persistence: .shared)
        }
    }

    @MainActor
    private static func accept(_ metadata: CKShare.Metadata, session: AppSession, persistence: PersistenceController) async {
        let invite = PendingInvite(
            treeName: metadata.share[CKShare.SystemFieldKey.title] as? String,
            rootRecordID: metadata.hierarchicalRootRecordID,
            zoneName: metadata.share.recordID.recordName == CKRecordNameZoneWideShare
                ? metadata.share.recordID.zoneID.zoneName : nil,
            knownTreeIDs: Set(persistence.allTrees().compactMap(\.uuid))
        )
        session.problem = nil

        // The owner tapped their own link, or someone who's already in tapped it again:
        // nothing to accept, just open the tree.
        let isHere = persistence.allTrees().contains { invite.matches(persistence.container.recordID(for: $0.objectID)) }
        log.notice("Invite opened, tree already here: \(isHere)")
        session.pendingInvite = invite
        if metadata.participantRole == .owner || (isHere && metadata.participantStatus == .accepted) {
            session.pendingInvite?.isAccepted = true
            return
        }

        guard let sharedStore = persistence.sharedStore else {
            fail(session)
            return
        }
        do {
            let accepted = try await persistence.container.acceptShareInvitations(from: [metadata], into: sharedStore)
            if let name = (accepted.first ?? metadata).share.currentUserParticipant?.userIdentity.nameComponents.flatMap(firstName) {
                session.suggestedName = name
            }
            session.pendingInvite?.isAccepted = true
        } catch {
            log.error("Accepting invite failed: \(error)")
            fail(session)
        }
    }

    @MainActor
    private static func fail(_ session: AppSession) {
        session.pendingInvite = nil
        session.problem = Problem(
            title: "Couldn't open the invite",
            message: "Check that you're online and signed into iCloud, then tap the invite link again."
        )
    }

    /// "Sarah" from "Sarah Miller", for "Sarah is on this one".
    static func firstName(_ components: PersonNameComponents) -> String? {
        let name = components.nickname ?? components.givenName ?? components.formatted(.name(style: .short))
        return name.trimmingCharacters(in: .whitespaces).isEmpty ? nil : name
    }
}

extension PersistenceController {
    func allTrees() -> [Tree] {
        (try? container.viewContext.fetch(NSFetchRequest<Tree>(entityName: "Tree"))) ?? []
    }
}
