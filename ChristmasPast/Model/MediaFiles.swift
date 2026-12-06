import CoreData
import ImageIO
import Photos
import UIKit

/// Reading the full-size photo or video behind a gallery tile, and saving it to the Photos app.
/// Full files are big, so they're read off the main thread and only when someone opens one.
enum MediaFiles {
    /// Largest side for a photo shown in the viewer: sharp at 3× zoom without decoding a 48 MP original.
    private static let displayPixelSize = 3000

    /// The photo, downsized for the screen. Nil if the file hasn't downloaded from iCloud yet.
    static func displayImage(for itemID: NSManagedObjectID, persistence: PersistenceController = .shared) async -> UIImage? {
        await persistence.container.performBackgroundTask { context in
            guard let item = try? context.existingObject(with: itemID) as? MediaItem,
                  let data = item.file?.data,
                  let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: displayPixelSize,
            ]
            guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            return UIImage(cgImage: image)
        }
    }

    /// A playable file for a video, written to the caches folder the first time it's opened.
    static func videoURL(for itemID: NSManagedObjectID, persistence: PersistenceController = .shared) async -> URL? {
        await persistence.container.performBackgroundTask { context in
            guard let item = try? context.existingObject(with: itemID) as? MediaItem else { return nil }
            let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Videos", isDirectory: true)
            let url = folder.appendingPathComponent((item.uuid ?? UUID()).uuidString).appendingPathExtension("mp4")
            if FileManager.default.fileExists(atPath: url.path) { return url }
            guard let data = item.file?.data else { return nil }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
                return url
            } catch {
                return nil
            }
        }
    }

    enum SaveError: LocalizedError {
        case notAllowed
        case notDownloaded

        var errorDescription: String? {
            switch self {
            case .notAllowed:
                "Christmas Past isn't allowed to add to your photos. Turn it on in Settings → Apps → Christmas Past → Photos."
            case .notDownloaded:
                "This one is still downloading from iCloud. Try again in a moment."
            }
        }
    }

    /// Saves the full-quality photo or video to the Photos app, dated when it was taken.
    static func saveToPhotos(_ itemID: NSManagedObjectID, persistence: PersistenceController = .shared) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw SaveError.notAllowed }

        let file: (data: Data, kind: MediaKind, takenAt: Date?)? = await persistence.container.performBackgroundTask { context in
            guard let item = try? context.existingObject(with: itemID) as? MediaItem,
                  let data = item.file?.data else { return nil }
            return (data, item.mediaKind, item.takenAt)
        }
        guard let file else { throw SaveError.notDownloaded }

        var videoURL: URL?
        if file.kind == .video {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
            try file.data.write(to: url)
            videoURL = url
        }
        defer { if let videoURL { try? FileManager.default.removeItem(at: videoURL) } }

        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.creationDate = file.takenAt
            if let videoURL {
                request.addResource(with: .video, fileURL: videoURL, options: nil)
            } else {
                request.addResource(with: .photo, data: file.data, options: nil)
            }
        }
    }
}

/// Decoded grid thumbnails, so scrolling a big gallery doesn't decode the same JPEGs over and over.
enum ThumbnailCache {
    private static let cache: NSCache<NSManagedObjectID, UIImage> = {
        let cache = NSCache<NSManagedObjectID, UIImage>()
        cache.countLimit = 400
        return cache
    }()

    static func image(for item: MediaItem) -> UIImage? {
        if let cached = cache.object(forKey: item.objectID) { return cached }
        guard let data = item.thumbnail, let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: item.objectID)
        return image
    }
}
