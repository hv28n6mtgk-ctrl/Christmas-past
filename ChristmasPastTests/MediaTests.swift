import CoreData
import Foundation
import ImageIO
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import ChristmasPast

@MainActor
struct MediaTests {
    /// A JPEG like a camera makes, with the date it was taken in its EXIF data.
    private func cameraJPEG(width: Int, height: Int, taken: String?) -> Data {
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return format
        }()).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
        var properties: [CFString: Any] = [:]
        if let taken {
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifDateTimeOriginal: taken]
        }
        CGImageDestinationAddImage(destination, image.cgImage!, properties as CFDictionary)
        CGImageDestinationFinalize(destination)
        return data as Data
    }

    @Test func photoKeepsFullSizeAndGetsSmallThumbnail() throws {
        let original = cameraJPEG(width: 2000, height: 1500, taken: "2019:12:25 08:30:00")
        let media = try MediaImporter.processPhoto(original)

        #expect(media.kind == .photo)
        #expect(media.data == original)  // stored untouched, full quality
        #expect(media.pixelWidth == 2000)
        #expect(media.pixelHeight == 1500)

        let thumbnail = try #require(UIImage(data: media.thumbnail))
        #expect(max(thumbnail.size.width, thumbnail.size.height) <= 480)
    }

    @Test func photoDateComesFromTheCamera() throws {
        let media = try MediaImporter.processPhoto(cameraJPEG(width: 100, height: 100, taken: "2019:12:25 08:30:00"))
        let taken = try #require(media.takenAt)
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour], from: taken)
        #expect(parts.year == 2019 && parts.month == 12 && parts.day == 25 && parts.hour == 8)
    }

    @Test func photoWithoutADateHasNone() throws {
        let media = try MediaImporter.processPhoto(cameraJPEG(width: 100, height: 100, taken: nil))
        #expect(media.takenAt == nil)
    }

    @Test func notAPhotoIsRejected() {
        #expect(throws: MediaImportError.self) {
            try MediaImporter.processPhoto(Data("hello".utf8))
        }
    }

    @Test func addedPhotoLandsInTheRightChristmas() async throws {
        let persistence = PersistenceController(inMemory: true)
        let tree = Tree.create(named: "Tree", ownerID: "me", ownerName: "Me", in: persistence)
        let ornament = try #require(tree.addOrnament(named: "Us", color: .red, in: persistence))
        persistence.save()

        var media = try MediaImporter.processPhoto(cameraJPEG(width: 100, height: 100, taken: nil))
        media.takenAt = Calendar.current.date(from: DateComponents(year: 2025, month: 1, day: 3, hour: 12))
        try await MediaImporter.add(media, toOrnament: ornament.objectID, addedByUserID: "me", addedByName: "Me", persistence: persistence)

        persistence.container.viewContext.refreshAllObjects()
        let item = try #require(ornament.allMedia.first)
        #expect(ornament.allMedia.count == 1)
        #expect(item.christmasYear == 2024)  // Jan 3 belongs to the Christmas just past
        #expect(item.addedByName == "Me")
        #expect(item.file?.data == media.data)
        #expect(item.objectID.persistentStore == ornament.objectID.persistentStore)
    }

    @Test func galleryCountText() throws {
        let persistence = PersistenceController(inMemory: true)
        let context = persistence.container.viewContext
        func items(photos: Int, videos: Int) -> [MediaItem] {
            (0..<photos).map { _ in MediaItem(context: context) } + (0..<videos).map { _ in
                let item = MediaItem(context: context)
                item.mediaKind = .video
                return item
            }
        }
        #expect(GallerySection(year: 2026, items: items(photos: 1, videos: 0)).countText == "1 photo")
        #expect(GallerySection(year: 2026, items: items(photos: 3, videos: 0)).countText == "3 photos")
        #expect(GallerySection(year: 2026, items: items(photos: 0, videos: 1)).countText == "1 video")
        #expect(GallerySection(year: 2026, items: items(photos: 5, videos: 1)).countText == "6 photos & videos")
        #expect(GallerySection(year: 2026, items: []).title == "Christmas 2026")
    }
}

struct PhotoGridTests {
    /// Widths of the gallery (screen width less its 16-point margins).
    @Test func iPhonesShowThreeAcross() {
        #expect(PhotoGrid.columnCount(forWidth: 0) == 3)    // before it's measured
        #expect(PhotoGrid.columnCount(forWidth: 343) == 3)  // iPhone SE
        #expect(PhotoGrid.columnCount(forWidth: 370) == 3)  // iPhone 17
        #expect(PhotoGrid.columnCount(forWidth: 408) == 3)  // Pro Max
    }

    @Test func widerScreensAddColumns() {
        #expect(PhotoGrid.columnCount(forWidth: 848) == 4)   // unfolded iPhone Duo
        #expect(PhotoGrid.columnCount(forWidth: 1000) == 5)  // 13-inch iPad, portrait
        #expect(PhotoGrid.columnCount(forWidth: 1344) == 7)  // 13-inch iPad, landscape
    }

    @Test(arguments: Array(stride(from: CGFloat(300), through: 2000, by: 50)))
    func photosNeverGetHuge(width: CGFloat) {
        let count = CGFloat(PhotoGrid.columnCount(forWidth: width))
        let tile = (width - PhotoGrid.spacing * (count - 1)) / count
        #expect(tile <= 2 * PhotoGrid.idealTile)
        #expect(count == 3 || tile >= PhotoGrid.idealTile)
    }
}
