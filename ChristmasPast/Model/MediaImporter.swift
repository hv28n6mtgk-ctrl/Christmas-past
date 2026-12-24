import AVFoundation
import CoreData
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// A video picked from Photos, copied to a temporary file we own.
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}

/// A photo or video ready to store: the file itself plus what the gallery needs to show it.
struct ProcessedMedia {
    var kind: MediaKind
    var data: Data
    var thumbnail: Data
    var takenAt: Date?
    var pixelWidth: Int
    var pixelHeight: Int
    var duration: Double
}

enum MediaImportError: LocalizedError {
    case unreadable
    case notEnoughSpace
    case videoCompressionFailed

    var errorDescription: String? {
        switch self {
        case .unreadable:
            "That photo or video couldn't be opened."
        case .notEnoughSpace:
            "There isn't enough free space on this phone to add that video. Free up some space, then add it again."
        case .videoCompressionFailed:
            "That video couldn't be prepared. Try adding it again."
        }
    }
}

/// Turns picks from the photo library into gallery items.
/// Photos are kept at full quality (so they can be printed). Videos can be any length:
/// up to 3 minutes they're compressed to 1080p HEVC, about a quarter the size of 4K. Longer ones are
/// compressed more the longer they are, to stay a size every phone can open (see `LongVideoPlan`).
enum MediaImporter {
    private static let thumbnailPixelSize = 480
    /// Longer videos than this are compressed to a size instead of a quality (the 1080p preset made up to 2.2 MB a second).
    static let longVideoSeconds: Double = 180

    /// `onProgress` hears how far along a video is, from 0 to 1. Long ones take a while.
    static func process(
        _ item: PhotosPickerItem,
        onProgress: @escaping @MainActor (Double) -> Void = { _ in }
    ) async throws -> ProcessedMedia {
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                throw MediaImportError.unreadable
            }
            defer { try? FileManager.default.removeItem(at: movie.url) }
            return try await processVideo(at: movie.url, onProgress: onProgress)
        }
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw MediaImportError.unreadable
        }
        return try processPhoto(data)
    }

    // MARK: - Photos

    static func processPhoto(_ data: Data) throws -> ProcessedMedia {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw MediaImportError.unreadable
        }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        var width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        var height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        if let orientation = properties[kCGImagePropertyOrientation] as? UInt32, (5...8).contains(orientation) {
            swap(&width, &height)  // rotated 90°
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: thumbnailPixelSize,
        ]
        guard let thumbnailImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let thumbnail = UIImage(cgImage: thumbnailImage).jpegData(compressionQuality: 0.8) else {
            throw MediaImportError.unreadable
        }

        return ProcessedMedia(
            kind: .photo,
            data: data,
            thumbnail: thumbnail,
            takenAt: photoDate(from: properties),
            pixelWidth: width,
            pixelHeight: height,
            duration: 0
        )
    }

    /// When the photo was taken, from the camera's EXIF data.
    static func photoDate(from properties: [CFString: Any]) -> Date? {
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let raw = exif?[kCGImagePropertyExifDateTimeOriginal]
            ?? exif?[kCGImagePropertyExifDateTimeDigitized]
            ?? tiff?[kCGImagePropertyTIFFDateTime]
        guard let text = raw as? String else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: text)
    }

    // MARK: - Videos

    static func processVideo(
        at url: URL,
        onProgress: @escaping @MainActor (Double) -> Void = { _ in }
    ) async throws -> ProcessedMedia {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard hasSpace(forVideoSeconds: duration, free: freeSpace()) else {
            throw MediaImportError.notEnoughSpace
        }

        var takenAt: Date?
        if let creation = try? await asset.load(.creationDate) {
            takenAt = try? await creation.load(.dateValue)
        }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: thumbnailPixelSize, height: thumbnailPixelSize)

        let frameTime = CMTime(seconds: min(0.5, duration / 2), preferredTimescale: 600)
        let (frame, _) = try await generator.image(at: frameTime)
        guard let thumbnail = UIImage(cgImage: frame).jpegData(compressionQuality: 0.8) else {
            throw MediaImportError.unreadable
        }

        var size = CGSize.zero
        var longPlan: LongVideoPlan?
        if let track = try await asset.loadTracks(withMediaType: .video).first {
            let natural = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let rotated = natural.applying(transform)
            size = CGSize(width: abs(rotated.width), height: abs(rotated.height))
            if duration > longVideoSeconds {
                let fps = Double(try await track.load(.nominalFrameRate))
                let plan = LongVideoPlan(size: natural, framesPerSecond: fps, seconds: duration)
                longPlan = plan
                let isTurned = (size.width > size.height) != (natural.width > natural.height)
                size = isTurned ? CGSize(width: plan.height, height: plan.width) : CGSize(width: plan.width, height: plan.height)
            } else {
                // 1080p export scales down anything bigger.
                let scale = min(1, 1920 / max(size.width, size.height, 1), 1080 / max(min(size.width, size.height), 1))
                size = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
            }
        }

        let compressed = try await compress(asset, longPlan: longPlan, onProgress: onProgress)
        defer { try? FileManager.default.removeItem(at: compressed) }
        // Mapped, not read into memory.
        let data = try Data(contentsOf: compressed, options: .alwaysMapped)

        return ProcessedMedia(
            kind: .video,
            data: data,
            thumbnail: thumbnail,
            takenAt: takenAt,
            pixelWidth: Int(size.width),
            pixelHeight: Int(size.height),
            duration: duration
        )
    }

    /// Whether a video fits: the compressed copy exists twice for a moment (temporary file, then the tree's).
    static func hasSpace(forVideoSeconds seconds: Double, free: Int64?) -> Bool {
        guard let free else { return true }
        let bytesPerSecond = 1_500_000.0  // 1080p HEVC with a little room to spare
        let bytes = seconds <= longVideoSeconds ? seconds * bytesPerSecond : LongVideoPlan.targetBytes * 1.1
        return Double(free) > bytes * 2
    }

    private static func freeSpace() -> Int64? {
        let values = try? FileManager.default.temporaryDirectory
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        // The simulator can answer 0, which means "don't know".
        return values?.volumeAvailableCapacityForImportantUsage.flatMap { $0 > 0 ? $0 : nil }
    }

    private static func compress(
        _ asset: AVAsset, longPlan: LongVideoPlan?, onProgress: @escaping @MainActor (Double) -> Void
    ) async throws -> URL {
        let hevc = await AVAssetExportSession.compatibility(ofExportPreset: AVAssetExportPresetHEVC1920x1080, with: asset, outputFileType: .mp4)
        let preset = hevc ? AVAssetExportPresetHEVC1920x1080 : AVAssetExportPreset1920x1080
        var interruptions = 0
        while true {
            let output = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension("mp4")
            do {
                if let longPlan {
                    try await LongVideoCompressor.export(asset, plan: longPlan, to: output, onProgress: onProgress)
                } else {
                    try await export(asset, preset: preset, to: output, onProgress: onProgress)
                }
                return output
            } catch {
                try? FileManager.default.removeItem(at: output)
                let code = (error as? AVError)?.code
                if code == .diskFull { throw MediaImportError.notEnoughSpace }
                // iOS stops video work when the app leaves the screen. Start this one over when it's back.
                guard code == .operationInterrupted, interruptions < 5 else { throw error }
                interruptions += 1
                await waitUntilActive()
            }
        }
    }

    private static func export(
        _ asset: AVAsset, preset: String, to output: URL, onProgress: @escaping @MainActor (Double) -> Void
    ) async throws {
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw MediaImportError.videoCompressionFailed
        }
        session.shouldOptimizeForNetworkUse = true

        if #available(iOS 18, *) {
            let watcher = Task {
                for await state in session.states(updateInterval: 0.5) {
                    if case .exporting(let progress) = state { await onProgress(progress.fractionCompleted) }
                }
            }
            defer { watcher.cancel() }
            try await session.export(to: output, as: .mp4)
        } else {
            session.outputURL = output
            session.outputFileType = .mp4
            let watcher = Task {
                while !Task.isCancelled {
                    await onProgress(Double(session.progress))
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
            defer { watcher.cancel() }
            await session.export()
            guard session.status == .completed else {
                throw session.error ?? MediaImportError.videoCompressionFailed
            }
        }
    }

    @MainActor
    private static func waitUntilActive() async {
        while UIApplication.shared.applicationState != .active {
            try? await Task.sleep(for: .milliseconds(500))
        }
    }

    // MARK: - Saving

    /// Adds one processed photo or video to an ornament and saves it, off the main thread.
    /// It lands in the same iCloud store as the ornament, so the whole family sees it.
    static func add(
        _ media: ProcessedMedia,
        toOrnament ornamentID: NSManagedObjectID,
        addedByUserID userID: String?,
        addedByName name: String?,
        persistence: PersistenceController = .shared
    ) async throws {
        try await persistence.container.performBackgroundTask { context in
            context.mergePolicy = NSMergeByPropertyStoreTrumpMergePolicy
            context.transactionAuthor = "app"
            guard let ornament = try context.existingObject(with: ornamentID) as? Ornament else { return }
            insert(media, into: ornament, addedByUserID: userID, addedByName: name, persistence: persistence)
            try context.save()
        }
    }

    /// Creates the gallery item and its full-size file in the ornament's context (doesn't save).
    @discardableResult
    static func insert(
        _ media: ProcessedMedia,
        into ornament: Ornament,
        addedByUserID userID: String?,
        addedByName name: String?,
        persistence: PersistenceController = .shared
    ) -> MediaItem {
        let item = persistence.insert(MediaItem.self, alongside: ornament)
        item.uuid = UUID()
        item.mediaKind = media.kind
        item.setTakenAt(media.takenAt ?? Date())
        item.thumbnail = media.thumbnail
        item.pixelWidth = Int32(media.pixelWidth)
        item.pixelHeight = Int32(media.pixelHeight)
        item.durationSeconds = media.duration
        item.addedAt = Date()
        item.addedByUserID = userID
        item.addedByName = name

        let file = persistence.insert(MediaFile.self, alongside: ornament)
        file.data = media.data
        item.file = file
        item.ornament = ornament
        return item
    }
}
