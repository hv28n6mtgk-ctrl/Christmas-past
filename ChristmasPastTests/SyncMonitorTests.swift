import CoreData
import Foundation
import Testing
@testable import ChristmasPast

/// The "Still downloading photos…" note on the tree.
@MainActor
struct SyncMonitorTests {
    private func makeMonitor() -> SyncMonitor {
        SyncMonitor(showAfter: .milliseconds(150), hideAfter: .milliseconds(150))
    }

    private func wait(_ milliseconds: Int) async {
        try? await Task.sleep(for: .milliseconds(milliseconds))
    }

    @Test func quickSaveSaysNothing() async {
        let monitor = makeMonitor()
        let id = UUID()
        monitor.eventChanged(id: id, type: .export, finished: false)
        await wait(20)
        monitor.eventChanged(id: id, type: .export, finished: true)
        await wait(400)
        #expect(monitor.activity == nil)
    }

    /// A tree's photos come in as one long step.
    @Test func longDownloadIsShownThenCleared() async {
        let monitor = makeMonitor()
        let id = UUID()
        monitor.eventChanged(id: id, type: .import, finished: false)
        #expect(monitor.activity == nil)
        await wait(300)
        #expect(monitor.activity == .downloading)

        monitor.eventChanged(id: id, type: .import, finished: true)
        await wait(30)
        #expect(monitor.activity == .downloading)  // iCloud's next step may be right behind
        await wait(400)
        #expect(monitor.activity == nil)
    }

    /// The routine checks at launch are a burst of short steps. They aren't worth a note.
    @Test func routineStepsSayNothing() async {
        let monitor = makeMonitor()
        for _ in 0..<12 {
            let id = UUID()
            monitor.eventChanged(id: id, type: .import, finished: false)
            await wait(25)
            monitor.eventChanged(id: id, type: .import, finished: true)
            await wait(10)
        }
        #expect(monitor.activity == nil)
    }

    @Test func uploadingAloneSaysUploading() async {
        let monitor = makeMonitor()
        let upload = UUID()
        monitor.eventChanged(id: upload, type: .export, finished: false)
        await wait(300)
        #expect(monitor.activity == .uploading)

        let download = UUID()
        monitor.eventChanged(id: download, type: .import, finished: false)
        #expect(monitor.activity == .downloading)
    }

    @Test func setupIsIgnored() async {
        let monitor = makeMonitor()
        monitor.eventChanged(id: UUID(), type: .setup, finished: false)
        await wait(300)
        #expect(monitor.activity == nil)
    }
}
