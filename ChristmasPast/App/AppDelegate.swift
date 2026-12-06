import CloudKit
import UIKit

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

enum InviteAcceptor {
    /// Posted on the main thread after an invite is accepted. `object` is the tree's name, if known.
    static let didAcceptInvite = Notification.Name("ChristmasPast.didAcceptInvite")

    static func accept(_ metadata: CKShare.Metadata) {
        let persistence = PersistenceController.shared
        guard let sharedStore = persistence.sharedStore else { return }
        let treeName = metadata.share[CKShare.SystemFieldKey.title] as? String

        persistence.container.acceptShareInvitations(from: [metadata], into: sharedStore) { _, error in
            if let error {
                print("Accepting invite failed: \(error)")
                return
            }
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: didAcceptInvite, object: treeName)
            }
        }
    }
}
