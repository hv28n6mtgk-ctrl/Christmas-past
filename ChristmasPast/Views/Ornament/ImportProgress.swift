import CoreData
import PhotosUI
import SwiftUI

/// Adds picked photos and videos one at a time (so a big batch doesn't use too much memory)
/// and keeps count for the "Adding 3 of 12…" pill.
@MainActor @Observable final class ImportProgress {
    private(set) var total = 0
    private(set) var finished = 0
    /// Why some picks couldn't be added, shown once the batch is done.
    var problems: [String] = []

    var isRunning: Bool { total > 0 }
    var current: Int { min(finished + 1, total) }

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
        Task {
            var failed: [String] = []
            while !queue.isEmpty {
                let pick = queue.removeFirst()
                do {
                    let media = try await MediaImporter.process(pick)
                    try await MediaImporter.add(media, toOrnament: ornamentID, addedByUserID: userID, addedByName: userName)
                } catch {
                    failed.append(error.localizedDescription)
                }
                finished += 1
            }
            total = 0
            finished = 0
            problems = failed
        }
    }

    private var queue: [PhotosPickerItem] = []
}
