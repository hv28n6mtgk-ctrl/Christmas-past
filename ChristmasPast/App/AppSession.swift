import CloudKit
import Observation

/// Who's using the app right now: their iCloud status and iCloud user ID.
@MainActor
@Observable
final class AppSession {
    /// nil until checked.
    var accountStatus: CKAccountStatus?
    /// Matches `Member.userID` for this person.
    var userID: String?

    func refresh() async {
        #if DEBUG
        // Xcode previews set these up by hand and can't use iCloud.
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return }
        if DemoData.isEnabled {
            accountStatus = .available
            userID = DemoData.userID
            return
        }
        #endif
        let status = await CloudIdentity.accountStatus()
        accountStatus = status
        if status == .available {
            userID = try? await CloudIdentity.currentUserID()
        }
    }
}
