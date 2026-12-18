import AVFoundation
import Foundation
import VideoConverterCore

final class AVFoundationConversionEngine: VideoConversionEngine, @unchecked Sendable {
    private let lock = NSLock()
    private var exportSession: AVAssetExportSession?
    private var cancelledFlag = false
    private var reader: AVAssetReader?
    private var writer: AVAssetWriter?

    func cancel() {
        lock.lock()
        cancelledFlag = true
        exportSession?.cancelExport()
        reader?.cancelReading()
        writer?.cancelWriting()
        lock.unlock()
    }

    private func isCancelled() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelledFlag
    }

    private func resetCancellation() {
        lock.lock()
        cancelledFlag = false
        exportSession = nil
        reader = nil
        writer = nil
        lock.unlock()
    }

    func probe(_ url: URL) async throws -> MediaInfo {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let durationSeconds = CMTimeGetSeconds(duration)
        if durationSeconds.isNaN || durationSeconds <= 0 {
            throw ConversionError.unreadableFile
        }
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        var width = 0
        var height = 0
        var codec = ""
        var fps = 30.0
        if let track = videoTracks.first {
            let natural = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let transformed = natural.applying(transform)
            width = Int(abs(transformed.width))
            height = Int(abs(transformed.height))
            if let descriptions = try? await track.load(.formatDescriptions) as? [CMFormatDescription],
               let first = descriptions.first {
                codec = fourCCString(from: CMFormatDescriptionGetMediaSubType(first))
            }
            let rate = try await track.load(.nominalFrameRate)
            if rate > 0 { fps = Double(rate) }
        }
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let fileSize = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        let ext = url.pathExtension.lowercased()
        return MediaInfo(
            durationSeconds: durationSeconds,
            displayWidth: width,
            displayHeight: height,
            fileSizeBytes: fileSize,
            videoCodecFourCC: codec,
            frameRate: fps,
            hasAudio: !audioTracks.isEmpty,
            containerDescription: ext
        )
    }

    func convert(
        _ request: ConversionRequest,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> ConversionResult {
        resetCancellation()
        let started = Date()
        try ensureStorage(for: request.outputURL)
        if request.settings.resolvedContainer.isAudioOnly {
            return try await exportWithSession(request: request, started: started, progress: progress)
        }
        if !request.settings.resolvedContainer.isAudioOnly && request.settings.preset == .audioOnlyM4A {
            throw ConversionError.noVideoTrack
        }
        if request.settings.preset == .custom && request.settings.resolvedQuality == .compact {
            return try await convertWithReaderWriter(request: request, started: started, progress: progress)
        }
        if request.settings.preset == .custom {
            return try await exportWithSession(request: request, started: started, progress: progress)
        }
        if request.settings.resolvedCodec == .hevc && !hevcExportAvailable() {
            throw ConversionError.codecUnavailable(.hevc)
        }
        return try await exportWithSession(request: request, started: started, progress: progress)
    }

    private func exportWithSession(
        request: ConversionRequest,
        started: Date,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> ConversionResult {
        var keepOutputFile = false
        defer {
            if !keepOutputFile {
                removePartialOutput(at: request.outputURL)
            }
        }
        let asset = AVURLAsset(url: request.sourceURL)
        guard let preset = exportPreset(for: request.settings) else {
            throw ConversionError.unsupportedOutput
        }
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw ConversionError.exportFailed("Could not create export session")
        }
        lock.lock()
        exportSession = session
        lock.unlock()
        session.outputURL = request.outputURL
        guard let fileType = avFileType(for: request.settings.resolvedContainer) else {
            throw ConversionError.unsupportedOutput
        }
        session.outputFileType = fileType
        session.shouldOptimizeForNetworkUse = true
        if let trim = request.settings.trim {
            let start = CMTime(seconds: trim.start, preferredTimescale: 600)
            let end = CMTime(seconds: trim.end, preferredTimescale: 600)
            session.timeRange = CMTimeRange(start: start, end: end)
        }
        let progressTask = Task {
            while !Task.isCancelled {
                let value = Double(session.progress)
                progress(min(max(value, 0), 1))
                if session.status != .waiting && session.status != .exporting { break }
                try await Task.sleep(nanoseconds: 200_000_000)
            }
        }
        defer { progressTask.cancel() }
        if #available(iOS 18.0, macOS 15.0, *) {
            try await session.export(to: request.outputURL, as: fileType)
        } else {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                session.exportAsynchronously {
                    switch session.status {
                    case .completed:
                        continuation.resume()
                    case .cancelled:
                        continuation.resume(throwing: ConversionError.cancelled)
                    case .failed:
                        let message = session.error?.localizedDescription ?? "Unknown export error"
                        continuation.resume(throwing: ConversionError.exportFailed(message))
                    default:
                        continuation.resume(throwing: ConversionError.exportFailed("Export ended unexpectedly"))
                    }
                }
            }
        }
        if isCancelled() {
            throw ConversionError.cancelled
        }
        progress(1)
        let elapsed = Date().timeIntervalSince(started)
        let info = try await probe(request.outputURL)
        let attrs = try FileManager.default.attributesOfItem(atPath: request.outputURL.path)
        let bytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        keepOutputFile = true
        return ConversionResult(
            outputURL: request.outputURL,
            outputByteSize: bytes,
            elapsedSeconds: elapsed,
            outputInfo: info
        )
    }

    private func convertWithReaderWriter(
        request: ConversionRequest,
        started: Date,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> ConversionResult {
        var keepOutputFile = false
        defer {
            if !keepOutputFile {
                removePartialOutput(at: request.outputURL)
            }
        }
        let asset = AVURLAsset(url: request.sourceURL)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        if request.settings.resolvedContainer.isAudioOnly {
            let result = try await exportWithSession(request: request, started: started, progress: progress)
            keepOutputFile = true
            return result
        }
        guard let videoTrack = videoTracks.first else {
            throw ConversionError.noVideoTrack
        }
        if request.settings.resolvedCodec == .hevc && !hevcEncodeAvailable() {
            throw ConversionError.codecUnavailable(.hevc)
        }
        let sourceInfo = try await probe(request.sourceURL)
        let outputSize = request.settings.scaledOutputSize(from: sourceInfo)
        let trim = request.settings.trim
        let range: CMTimeRange
        if let trim {
            let start = CMTime(seconds: trim.start, preferredTimescale: 600)
            let end = CMTime(seconds: trim.end, preferredTimescale: 600)
            range = CMTimeRange(start: start, end: end)
        } else {
            let duration = try await asset.load(.duration)
            range = CMTimeRange(start: .zero, duration: duration)
        }
        let trimDuration = CMTimeGetSeconds(range.duration)
        if trimDuration <= 0 {
            throw ConversionError.unreadableFile
        }
        let reader = try AVAssetReader(asset: asset)
        lock.lock()
        self.reader = reader
        lock.unlock()
        reader.timeRange = range
        let videoOutput = AVAssetReaderTrackOutput(
            track: videoTrack,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            ]
        )
        videoOutput.alwaysCopiesSampleData = false
        reader.add(videoOutput)
        let writer = try AVAssetWriter(outputURL: request.outputURL, fileType: avFileType(for: request.settings.resolvedContainer) ?? .mp4)
        lock.lock()
        self.writer = writer
        lock.unlock()
        let bitrate = estimatedVideoBitrate(
            width: outputSize.width,
            height: outputSize.height,
            frameRate: sourceInfo.frameRate,
            codec: request.settings.resolvedCodec,
            quality: request.settings.resolvedQuality
        )
        let codecType = request.settings.resolvedCodec == .hevc ? AVVideoCodecType.hevc : AVVideoCodecType.h264
        let transform = try await videoTrack.load(.preferredTransform)
        let videoInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: codecType,
                AVVideoWidthKey: outputSize.width,
                AVVideoHeightKey: outputSize.height,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: bitrate,
                ],
            ]
        )
        videoInput.expectsMediaDataInRealTime = false
        videoInput.transform = transform
        writer.add(videoInput)
        var audioInput: AVAssetWriterInput?
        var audioOutput: AVAssetReaderTrackOutput?
        let includeAudio = sourceInfo.hasAudio && !request.settings.removeAudio
        if includeAudio, let audioTrack = try await asset.loadTracks(withMediaType: .audio).first {
            audioOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsNonInterleaved: false,
            ])
            if let audioOutput {
                reader.add(audioOutput)
                audioInput = AVAssetWriterInput(
                    mediaType: .audio,
                    outputSettings: [
                        AVFormatIDKey: kAudioFormatMPEG4AAC,
                        AVSampleRateKey: 44_100,
                        AVNumberOfChannelsKey: 2,
                        AVEncoderBitRateKey: request.settings.audioBitrate,
                    ]
                )
                audioInput?.expectsMediaDataInRealTime = false
                if let audioInput {
                    writer.add(audioInput)
                }
            }
        }
        reader.startReading()
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        try await processSamples(
            reader: reader,
            writer: writer,
            videoOutput: videoOutput,
            videoInput: videoInput,
            audioOutput: audioOutput,
            audioInput: audioInput,
            trimDuration: trimDuration,
            progress: progress
        )
        await writer.finishWriting()
        if isCancelled() || reader.status == .cancelled {
            throw ConversionError.cancelled
        }
        if writer.status == .failed {
            throw ConversionError.exportFailed(writer.error?.localizedDescription ?? "Writer failed")
        }
        progress(1)
        let elapsed = Date().timeIntervalSince(started)
        let info = try await probe(request.outputURL)
        let attrs = try FileManager.default.attributesOfItem(atPath: request.outputURL.path)
        let bytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        keepOutputFile = true
        return ConversionResult(
            outputURL: request.outputURL,
            outputByteSize: bytes,
            elapsedSeconds: elapsed,
            outputInfo: info
        )
    }

    private func processSamples(
        reader: AVAssetReader,
        writer: AVAssetWriter,
        videoOutput: AVAssetReaderTrackOutput,
        videoInput: AVAssetWriterInput,
        audioOutput: AVAssetReaderTrackOutput?,
        audioInput: AVAssetWriterInput?,
        trimDuration: Double,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        var videoDone = false
        var audioDone = audioInput == nil
        var lastProgress = 0.0
        while (reader.status == .reading && !videoDone) || !audioDone {
            if isCancelled() {
                reader.cancelReading()
                writer.cancelWriting()
                throw ConversionError.cancelled
            }
            if !videoDone, videoInput.isReadyForMoreMediaData {
                if let sample = videoOutput.copyNextSampleBuffer() {
                    let time = CMSampleBufferGetPresentationTimeStamp(sample)
                    let seconds = CMTimeGetSeconds(time)
                    videoInput.append(sample)
                    let value = min(seconds / trimDuration, 1)
                    if value - lastProgress > 0.01 {
                        lastProgress = value
                        progress(value)
                    }
                } else {
                    videoInput.markAsFinished()
                    videoDone = true
                }
            }
            if let audioOutput, let audioInput, !audioDone, audioInput.isReadyForMoreMediaData {
                if let sample = audioOutput.copyNextSampleBuffer() {
                    audioInput.append(sample)
                } else {
                    audioInput.markAsFinished()
                    audioDone = true
                }
            }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
    }

    private func exportPreset(for settings: ConversionSettings) -> String? {
        if settings.resolvedContainer.isAudioOnly {
            return AVAssetExportPresetAppleM4A
        }
        if settings.resolvedCodec == .hevc {
            switch settings.resolvedResolution {
            case .uhd4K: return AVAssetExportPresetHEVC3840x2160
            case .p1080: return AVAssetExportPresetHEVC1920x1080
            case .p720: return AVAssetExportPresetHEVC1280x720
            case .p480: return AVAssetExportPresetHEVCHighestQuality
            case .original: return AVAssetExportPresetHEVCHighestQuality
            }
        }
        switch settings.resolvedResolution {
        case .uhd4K: return AVAssetExportPreset3840x2160
        case .p1080: return AVAssetExportPreset1920x1080
        case .p720: return AVAssetExportPreset1280x720
        case .p480: return AVAssetExportPreset960x540
        case .original: return AVAssetExportPresetHighestQuality
        }
    }

    private func avFileType(for container: OutputContainer) -> AVFileType? {
        switch container {
        case .mp4: return .mp4
        case .mov: return .mov
        case .m4v: return .m4v
        case .m4a: return .m4a
        }
    }

    private func hevcExportAvailable() -> Bool {
        AVAssetExportSession.allExportPresets().contains(AVAssetExportPresetHEVC1920x1080)
    }

    private func hevcEncodeAvailable() -> Bool {
        hevcExportAvailable()
    }

    private func removePartialOutput(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    private func ensureStorage(for url: URL) throws {
        let attrs = try FileManager.default.attributesOfFileSystem(forPath: NSTemporaryDirectory())
        let free = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        if free < 50_000_000 {
            throw ConversionError.notEnoughStorage
        }
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private func fourCCString(from code: FourCharCode) -> String {
        let bytes: [UInt8] = [
            UInt8((code >> 24) & 0xff),
            UInt8((code >> 16) & 0xff),
            UInt8((code >> 8) & 0xff),
            UInt8(code & 0xff),
        ]
        return String(bytes: bytes, encoding: .ascii) ?? ""
    }
}