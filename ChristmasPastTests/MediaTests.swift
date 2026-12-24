import AVFoundation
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

    /// A video that lasts `seconds`, one 320×240 frame every 5 seconds, with a hum. Turned like a phone held upright.
    private func makeVideo(seconds: Int) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 240,
        ])
        video.transform = CGAffineTransform(rotationAngle: .pi / 2)
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: nil)
        let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64_000,
        ])
        writer.add(video)
        writer.add(audio)
        try #require(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        // Feed whichever is ready: the writer holds one back until the other catches up.
        var pictures = Array(stride(from: 0, to: seconds, by: 5))
        var sounds = pictures
        while !pictures.isEmpty || !sounds.isEmpty {
            if !pictures.isEmpty, video.isReadyForMoreMediaData {
                var buffer: CVPixelBuffer?
                CVPixelBufferCreate(nil, 320, 240, kCVPixelFormatType_32BGRA, nil, &buffer)
                let time = CMTime(value: CMTimeValue(pictures.removeFirst()), timescale: 1)
                try #require(adaptor.append(try #require(buffer), withPresentationTime: time))
                if pictures.isEmpty { video.markAsFinished() }
            } else if !sounds.isEmpty, audio.isReadyForMoreMediaData {
                try #require(audio.append(try hum(from: sounds.removeFirst(), seconds: 5)))
                if sounds.isEmpty { audio.markAsFinished() }
            } else {
                try #require(writer.status == .writing)
                try await Task.sleep(for: .milliseconds(2))
            }
        }
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(seconds), timescale: 1))
        await writer.finishWriting()
        try #require(writer.status == .completed)
        return url
    }

    private func hum(from start: Int, seconds: Int) throws -> CMSampleBuffer {
        let rate = 44_100
        let samples = (0..<(rate * seconds)).map { Int16(8000 * sin(Double($0) * 440 * 2 * .pi / Double(rate))) }
        let format = try #require(AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(rate), channels: 1, interleaved: true))
        let bytes = samples.count * 2
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: bytes, flags: 0, blockBufferOut: &block)
        _ = samples.withUnsafeBytes { CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block!, offsetIntoDestination: 0, dataLength: bytes) }
        var sample: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: nil, dataBuffer: try #require(block), formatDescription: format.formatDescription, sampleCount: samples.count,
            presentationTimeStamp: CMTime(value: CMTimeValue(start), timescale: 1), packetDescriptions: nil, sampleBufferOut: &sample
        )
        return try #require(sample)
    }

    /// Videos used to stop at 2 minutes. Dec 24: any length. Past 3 minutes they go through LongVideoCompressor.
    @Test(arguments: [120, 1200])
    func videosOfAnyLengthAreKeptWhole(seconds: Int) async throws {
        let url = try await makeVideo(seconds: seconds)
        defer { try? FileManager.default.removeItem(at: url) }
        var progress: [Double] = []
        let media = try await MediaImporter.processVideo(at: url) { progress.append($0) }
        #expect(progress == progress.sorted())
        #expect(progress.allSatisfy { (0...1).contains($0) })
        #expect(media.kind == .video)
        #expect(abs(media.duration - Double(seconds)) < 6)
        #expect(media.pixelWidth == 240 && media.pixelHeight == 320)  // upright, as filmed

        // Look inside the stored file: whole length, still upright, with its sound.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mp4")
        try media.data.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let stored = AVURLAsset(url: file)
        #expect(abs(try await stored.load(.duration).seconds - Double(seconds)) < 6)
        let track = try #require(try await stored.loadTracks(withMediaType: .video).first)
        let size = try await track.load(.naturalSize).applying(track.load(.preferredTransform))
        #expect(abs(size.width) == 240 && abs(size.height) == 320)
        let sound = try #require(try await stored.loadTracks(withMediaType: .audio).first)
        #expect(abs(try await sound.load(.timeRange).duration.seconds - Double(seconds)) < 6)
    }

    @Test(arguments: [181.0, 301, 600, 1800, 3600, 7200, 10_000])
    func longVideosStayASizePhonesCanOpen(seconds: Double) {
        let plan = LongVideoPlan(size: CGSize(width: 3840, height: 2160), framesPerSecond: 60, seconds: seconds)
        let megabytes = Double(plan.videoBitRate + plan.audioBitRate) * seconds / 8 / 1_000_000
        #expect(megabytes <= 460)
        #expect(plan.width % 2 == 0 && plan.height % 2 == 0)
        #expect(plan.height >= 360 && plan.height <= 1080)
    }

    @Test func longerVideosAreCompressedMore() {
        func plan(_ minutes: Double, _ size: CGSize = CGSize(width: 1920, height: 1080)) -> LongVideoPlan {
            LongVideoPlan(size: size, framesPerSecond: 60, seconds: minutes * 60)
        }
        #expect(plan(10).height == 1080)
        #expect(plan(30).height == 720)
        #expect(plan(120).height < 720)
        #expect(plan(120).framesPerSecond == 30)
        #expect(plan(30, CGSize(width: 640, height: 480)).height == 480)  // never blown up
    }

    @Test func videoNeedsRoomOnThePhone() {
        let gigabyte: Int64 = 1_000_000_000
        #expect(MediaImporter.hasSpace(forVideoSeconds: 60, free: gigabyte))
        #expect(!MediaImporter.hasSpace(forVideoSeconds: 3600, free: gigabyte / 2))
        #expect(MediaImporter.hasSpace(forVideoSeconds: 3600, free: 2 * gigabyte))
        #expect(MediaImporter.hasSpace(forVideoSeconds: 3600, free: nil))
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
