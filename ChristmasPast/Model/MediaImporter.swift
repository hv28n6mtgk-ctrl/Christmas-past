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
    case videoTooLong(seconds: Double)
    case videoCompressionFailed

    var errorDescription: String? {
        switch self {
        case .unreadable:
            "That photo or video couldn't be opened."
        case .videoTooLong(let seconds):
            "Videos can be up to 2 minutes. This one is \(Self.minutesAndSeconds(seconds)). Trim it in the Photos app (Edit), then add it again."
        case .videoCompressionFailed:
            "That video couldn't be prepared. Try adding it again."
        }
    }

    private static func minutesAndSeconds(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Turns picks from the photo library into gallery items.
/// Photos are kept at full quality (so they can be printed). Videos are capped at 2 minutes and
/// compressed to 1080p HEVC, about a quarter the size of 4K.
enum MediaImporter {
    private static let thumbnailPixelSize = 480

    static func process(_ item: PhotosPickerItem) async throws -> ProcessedMedia {
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                throw MediaImportError.unreadable
            }
            defer { try? FileManager.default.removeItem(at: movie.url) }
            return try await processVideo(at: movie.url)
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

    static func processVideo(at url: URL) async throws -> ProcessedMedia {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration <= TreeRules.maxVideoSeconds + 0.5 else {
            throw MediaImportError.videoTooLong(seconds: duration)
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
        if let track = try await asset.loadTracks(withMediaType: .video).first {
            let natural = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let rotated = natural.applying(transform)
            size = CGSize(width: abs(rotated.width), height: abs(rotated.height))
            // 1080p export scales down anything bigger.
            let scale = min(1, 1920 / max(size.width, size.height, 1), 1080 / max(min(size.width, size.height), 1))
            size = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        }

        let compressed = try await compress(asset)
        defer { try? FileManager.default.removeItem(at: compressed) }
        let data = try Data(contentsOf: compressed, options: .mappedIfSafe)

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

    private static func compress(_ asset: AVAsset) async throws -> URL {
        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        let hevc = await AVAssetExportSession.compatibility(ofExportPreset: AVAssetExportPresetHEVC1920x1080, with: asset, outputFileType: .mp4)
        let preset = hevc ? AVAssetExportPresetHEVC1920x1080 : AVAssetExportPreset1920x1080
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw MediaImportError.videoCompressionFailed
        }
        session.shouldOptimizeForNetworkUse = true

        if #available(iOS 18, *) {
            try await session.export(to: output, as: .mp4)
        } else {
            session.outputURL = output
            session.outputFileType = .mp4
            await session.export()
            guard session.status == .completed else {
                throw session.error ?? MediaImportError.videoCompressionFailed
            }
        }
        return output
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
