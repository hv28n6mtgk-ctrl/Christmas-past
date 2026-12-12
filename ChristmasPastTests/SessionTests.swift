import CloudKit
import Foundation
import Testing
@testable import ChristmasPast

/// Knowing who's using the app, even when iCloud stumbles. Losing that mid-join sent people
/// back to "Which one is you?" with nothing picked.
@MainActor
struct SessionTests {
    private struct Offline: Error {}

    private let defaults: UserDefaults

    init() {
        let name = "SessionTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
    }

    private func signedInSession() async -> AppSession {
        let session = AppSession(defaults: defaults)
        await session.refresh(status: { .available }, userID: { "sarah" }, retryDelay: .zero)
        return session
    }

    @Test func failedLookupKeepsWhoYouAre() async {
        let session = await signedInSession()
        await session.refresh(status: { .available }, userID: { throw Offline() }, retryDelay: .zero)
        #expect(session.userID == "sarah")
        #expect(session.accountStatus == .available)
    }

    @Test(arguments: [CKAccountStatus.couldNotDetermine, .temporarilyUnavailable])
    func iCloudHiccupKeepsTheScreen(status: CKAccountStatus) async {
        let session = await signedInSession()
        await session.refresh(status: { status }, userID: { throw Offline() }, retryDelay: .zero)
        #expect(session.accountStatus == .available)
        #expect(session.userID == "sarah")
    }

    @Test func briefSignedOutAnswerIsCheckedAgain() async {
        let session = await signedInSession()
        var answers: [CKAccountStatus] = [.noAccount, .available]
        await session.refresh(status: { answers.removeFirst() }, userID: { "sarah" }, retryDelay: .zero)
        #expect(session.accountStatus == .available)
        #expect(session.userID == "sarah")
    }

    @Test func rememberedWhenOpenedOffline() async {
        _ = await signedInSession()
        let nextLaunch = AppSession(defaults: defaults)
        await nextLaunch.refresh(status: { .available }, userID: { throw Offline() }, retryDelay: .zero)
        #expect(nextLaunch.userID == "sarah")
    }

    @Test func firstLookupIsRetried() async {
        let session = AppSession(defaults: defaults)
        var tries = 0
        await session.refresh(status: { .available }, userID: {
            tries += 1
            if tries < 3 { throw Offline() }
            return "sarah"
        }, retryDelay: .zero)
        #expect(session.userID == "sarah")
        #expect(tries == 3)
    }

    @Test func signingOutForgetsYou() async {
        let session = await signedInSession()
        await session.refresh(status: { .noAccount }, userID: { throw Offline() }, retryDelay: .zero)
        #expect(session.accountStatus == .noAccount)
        #expect(session.userID == nil)
        #expect(AppSession(defaults: defaults).userID == nil)
    }

    @Test func switchingAppleIDsSwitchesYou() async {
        let session = await signedInSession()
        await session.refresh(status: { .available }, userID: { "mike" }, retryDelay: .zero)
        #expect(session.userID == "mike")
        #expect(AppSession(defaults: defaults).userID == "mike")
    }

    /// Tapping the link again has to find the tree that's already on the phone.
    @Test func inviteFindsItsTreeByZone() {
        let invite = PendingInvite(zoneName: "share.1", knownTreeIDs: [])
        func record(zone: String) -> CKRecord.ID {
            CKRecord.ID(recordName: "tree", zoneID: CKRecordZone.ID(zoneName: zone, ownerName: "dad"))
        }
        #expect(invite.matches(record(zone: "share.1")))
        #expect(!invite.matches(record(zone: "share.2")))
        #expect(!invite.matches(nil))
        #expect(!PendingInvite(knownTreeIDs: []).matches(record(zone: "share.1")))
    }
}
