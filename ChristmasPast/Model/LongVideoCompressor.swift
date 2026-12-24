import AVFoundation

/// How hard to compress a long video so the finished file stays a size every phone can open.
struct LongVideoPlan: Equatable {
    /// Core Data loads a whole file into memory to open or sync it (a 1.9 GB video used 1.9 GB), and crashes past
    /// 2 GB. The tree syncs to everyone, so the file has to suit the family's oldest phone.
    static let targetBytes = 450_000_000.0

    var width: Int
    var height: Int
    var framesPerSecond: Double
    var videoBitRate: Int
    var audioBitRate: Int

    /// - Parameter size: the video as recorded (before any rotation).
    init(size: CGSize, framesPerSecond sourceFPS: Double, seconds: Double) {
        let bitsPerSecond = Self.targetBytes * 8 / max(seconds, 1)
        audioBitRate = bitsPerSecond > 800_000 ? 128_000 : 64_000
        // The floor keeps very long videos watchable. It only outgrows the target after about 3 hours.
        videoBitRate = Int(min(10_000_000, max(300_000, bitsPerSecond * 0.97 - Double(audioBitRate))))

        // Fewer pixels and frames when there's less to spend on each.
        let shortSide: CGFloat = switch videoBitRate {
        case 4_000_000...: 1080
        case 1_000_000...: 720
        case 450_000...: 540
        default: 360
        }
        let scale = min(1, shortSide / max(min(size.width, size.height), 1), shortSide * 16 / 9 / max(size.width, size.height, 1))
        width = Self.even(size.width * scale)
        height = Self.even(size.height * scale)
        framesPerSecond = min(sourceFPS > 0 ? sourceFPS : 30, videoBitRate >= 4_000_000 ? 60 : 30)
    }

    /// Video encoders want even sizes.
    private static func even(_ length: CGFloat) -> Int { max(2, Int((length / 2).rounded()) * 2) }
}

/// Compresses a video to a plan. (Apple's ready-made export presets can't aim for a file size.)
enum LongVideoCompressor {
    static func export(
        _ asset: AVAsset, plan: LongVideoPlan, to output: URL, onProgress: @escaping @MainActor (Double) -> Void
    ) async throws {
        guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first else {
            throw MediaImportError.unreadable
        }
        let duration = try await asset.load(.duration)
        let transform = try await videoTrack.load(.preferredTransform)
        // Newer iPhones record a second, spatial sound track that's switched off. Use the ordinary one.
        var audioTrack: AVAssetTrack?
        for track in try await asset.loadTracks(withMediaType: .audio) where try await track.load(.isEnabled) {
            audioTrack = track
            break
        }

        let reader = try AVAssetReader(asset: asset)
        let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true

        // Standard color, so HDR videos look right on every phone.
        let color = [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ]
        let videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            kCVPixelBufferWidthKey as String: plan.width,
            kCVPixelBufferHeightKey as String: plan.height,
            AVVideoColorPropertiesKey: color,
        ])
        videoOutput.alwaysCopiesSampleData = false
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: plan.width,
            AVVideoHeightKey: plan.height,
            AVVideoColorPropertiesKey: color,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: plan.videoBitRate,
                AVVideoExpectedSourceFrameRateKey: Int(plan.framesPerSecond.rounded()),
                AVVideoMaxKeyFrameIntervalDurationKey: 4,
            ],
        ])
        videoInput.transform = transform
        videoInput.expectsMediaDataInRealTime = false
        guard reader.canAdd(videoOutput), writer.canAdd(videoInput) else { throw MediaImportError.videoCompressionFailed }
        reader.add(videoOutput)
        writer.add(videoInput)

        var audio: (output: AVAssetReaderTrackOutput, input: AVAssetWriterInput)?
        if let audioTrack {
            let audioOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
            ])
            let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: plan.audioBitRate,
            ])
            audioInput.expectsMediaDataInRealTime = false
            if reader.canAdd(audioOutput), writer.canAdd(audioInput) {
                reader.add(audioOutput)
                writer.add(audioInput)
                audio = (audioOutput, audioInput)
            }
        }

        guard writer.startWriting() else { throw writer.error ?? MediaImportError.videoCompressionFailed }
        guard reader.startReading() else {
            writer.cancelWriting()
            throw reader.error ?? MediaImportError.videoCompressionFailed
        }
        writer.startSession(atSourceTime: .zero)

        // Skips frames when the plan has fewer than the video (a little early is fine: frame times wobble).
        let frameGap = 1 / plan.framesPerSecond
        var nextFrame = -Double.infinity
        let keepFrame: (Double) -> Bool = { time in
            guard time >= nextFrame - frameGap * 0.25 else { return false }
            nextFrame = max(nextFrame + frameGap, time + frameGap * 0.5)
            return true
        }
        let total = max(duration.seconds, 0.1)
        var lastPercent = -1
        let report: (Double) -> Void = { time in
            let percent = Int(min(1, time / total) * 100)
            guard percent > lastPercent else { return }
            lastPercent = percent
            Task { @MainActor in onProgress(Double(percent) / 100) }
        }

        // Picture and sound have to be fed side by side: the writer waits for whichever falls behind.
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await copy(from: videoOutput, to: videoInput, on: "video") { sample in
                    let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
                    report(time)
                    return keepFrame(time)
                }
            }
            if let audio {
                group.addTask { await copy(from: audio.output, to: audio.input, on: "audio") { _ in true } }
            }
        }

        guard reader.status == .completed, writer.status == .writing else {
            let error = reader.error ?? writer.error
            reader.cancelReading()
            writer.cancelWriting()
            throw error ?? MediaImportError.videoCompressionFailed
        }
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? MediaImportError.videoCompressionFailed }
    }

    /// Moves every sample `keep` wants from the reader to the writer, as fast as the writer takes them.
    private static func copy(
        from output: AVAssetReaderOutput, to input: AVAssetWriterInput, on name: String,
        keep: @escaping (CMSampleBuffer) -> Bool
    ) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            var isDone = false
            input.requestMediaDataWhenReady(on: DispatchQueue(label: "ChristmasPast.compress.\(name)")) {
                while !isDone, input.isReadyForMoreMediaData {
                    let copied = autoreleasepool { () -> Bool in
                        guard let sample = output.copyNextSampleBuffer() else { return false }
                        return keep(sample) ? input.append(sample) : true
                    }
                    if !copied {
                        isDone = true
                        input.markAsFinished()
                        done.resume()
                    }
                }
            }
        }
    }
}
