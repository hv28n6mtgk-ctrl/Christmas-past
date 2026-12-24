import CoreData
import PhotosUI
import SwiftUI

/// Adds picked photos and videos one at a time (so a big batch doesn't use too much memory)
/// and keeps count for the "Adding 3 of 12…" pill.
@MainActor @Observable final class ImportProgress {
    private(set) var total = 0
    private(set) var finished = 0
    /// How far along the current video is, 0 to 1. Nil for photos, which are quick.
    private(set) var videoProgress: Double?
    /// Why some picks couldn't be added, shown once the batch is done.
    var problems: [String] = []

    var isRunning: Bool { total > 0 }
    var current: Int { min(finished + 1, total) }

    /// "Adding 3 of 12…", with "45%" after it for a video.
    var text: String {
        let count = "Adding \(current) of \(total)\u{2026}"
        guard let videoProgress else { return count }
        return "\(count) \(Int((videoProgress * 100).rounded()))%"
    }

    func add(_ picks: [PhotosPickerItem], to ornament: Ornament, userID: String?, userName: String?) {
        guard !picks.isEmpty else { return }
        let ornamentID = ornament.objectID
        let isNewBatch = !isRunning
        total += picks.count
        guard isNewBatch else {
            queue.append(contentsOf: picks)
            return
        }
        queue = picks
        // A long video takes minutes, and iOS stops working on it if the screen locks.
        UIApplication.shared.isIdleTimerDisabled = true
        Task {
            var failed: [String] = []
            while !queue.isEmpty {
                let pick = queue.removeFirst()
                do {
                    let media = try await MediaImporter.process(pick) { [weak self] in self?.videoProgress = $0 }
                    try await MediaImporter.add(media, toOrnament: ornamentID, addedByUserID: userID, addedByName: userName)
                } catch {
                    failed.append(error.localizedDescription)
                }
                videoProgress = nil
                finished += 1
            }
            UIApplication.shared.isIdleTimerDisabled = false
            total = 0
            finished = 0
            problems = failed
        }
    }

    private var queue: [PhotosPickerItem] = []
}
