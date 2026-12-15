import CoreData
import Observation

/// Whether iCloud is busy bringing the tree in, or sending this phone's photos up.
///
/// A phone that just joined fills in its tree over several minutes (pieces arrive in the order they were
/// last changed, so even the star can come late). The tree screen says so, so nobody thinks pieces are missing.
/// Quick saves and the routine checks at launch don't count. On a real phone those are short steps (under
/// about 1.5 s each), while bringing in a tree's photos is one long step (minutes), so only a step that keeps
/// going for a few seconds is mentioned.
@MainActor
@Observable
final class SyncMonitor {
    static let shared = SyncMonitor()

    enum Activity: Equatable {
        case downloading
        case uploading
    }

    /// What to show, or nil when there's nothing worth mentioning.
    private(set) var activity: Activity?

    private let showAfter: Duration
    private let hideAfter: Duration

    private var running: [UUID: (type: NSPersistentCloudKitContainer.EventType, started: ContinuousClock.Instant)] = [:]
    private var pending: Task<Void, Never>?
    private var observer: NSObjectProtocol?

    /// - Parameters:
    ///   - showAfter: How long one step has to keep going before it's mentioned.
    ///   - hideAfter: How long it has to stay quiet before the note goes away (the next step may be right behind).
    init(showAfter: Duration = .seconds(3), hideAfter: Duration = .seconds(1.5)) {
        self.showAfter = showAfter
        self.hideAfter = hideAfter
    }

    func start(watching container: NSPersistentCloudKitContainer) {
        #if DEBUG
        // Screenshots of the note: `-DemoSyncing 1` (simulator: `defaults write ... DemoSyncing -bool YES`).
        if UserDefaults.standard.bool(forKey: "DemoSyncing") {
            activity = .downloading
            return
        }
        #endif
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: container, queue: .main
        ) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { return }
            let (id, type, finished) = (event.identifier, event.type, event.endDate != nil)
            MainActor.assumeIsolated {
                self?.eventChanged(id: id, type: type, finished: finished)
            }
        }
    }

    /// One of iCloud's sync steps started or finished.
    func eventChanged(id: UUID, type: NSPersistentCloudKitContainer.EventType, finished: Bool) {
        guard type == .import || type == .export else { return }
        if finished {
            running[id] = nil
        } else if running[id] == nil {
            running[id] = (type, .now)
        }
        update()
    }

    private var current: Activity? {
        if running.values.contains(where: { $0.type == .import }) { return .downloading }
        if running.values.contains(where: { $0.type == .export }) { return .uploading }
        return nil
    }

    private func update() {
        pending?.cancel()
        guard let current else {
            // Quiet for a moment: done.
            pending = after(hideAfter) { $0.activity = nil }
            return
        }
        if activity != nil {
            activity = current
            return
        }
        let longest = ContinuousClock.now - (running.values.map(\.started).min() ?? .now)
        if longest >= showAfter {
            activity = current
        } else {
            pending = after(showAfter - longest) { $0.update() }
        }
    }

    private func after(_ delay: Duration, _ change: @escaping @MainActor (SyncMonitor) -> Void) -> Task<Void, Never> {
        Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            change(self)
        }
    }
}
