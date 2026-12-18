import Foundation
import Observation
import Photos
import VideoConverterCore

@MainActor
@Observable
final class ConverterModel {
    enum Phase: Equatable {
        case empty
        case loading
        case ready
        case converting(progress: Double, elapsed: TimeInterval)
        case finished(ConversionResult)
        case failed(ConversionError)
    }

    var phase: Phase = .empty
    var sourceURL: URL?
    var sourceDisplayName = ""
    var mediaInfo: MediaInfo?
    var settings: ConversionSettings = ConversionPreset.shareable1080p.defaultSettings()
    var estimatedOutputBytes: Int64 = 0
    var thumbnailData: Data?
    var trimEnabled = false
    var trimStart: Double = 0
    var trimEnd: Double = 0
    var trimValidationMessage: String?

    private var engine: any VideoConversionEngine
    private var conversionTask: Task<Void, Never>?
    private var securityScoped = false

    init(engine: (any VideoConversionEngine)? = nil) {
        self.engine = engine ?? ConversionEngineFactory.makeDefaultEngine()
    }

    func selectPreset(_ preset: ConversionPreset) {
        settings = preset.defaultSettings()
        if preset == .audioOnlyM4A {
            trimEnabled = false
        }
        refreshEstimates()
    }

    func loadSource(from url: URL, displayName: String) {
        conversionTask?.cancel()
        releaseSecurityScope()
        phase = .loading
        sourceURL = url
        sourceDisplayName = displayName
        if url.startAccessingSecurityScopedResource() {
            securityScoped = true
        }
        Task {
            do {
                let info = try await engine.probe(url)
                mediaInfo = info
                trimStart = 0
                trimEnd = info.durationSeconds
                settings = ConversionPreset.shareable1080p.defaultSettings()
                refreshEstimates()
                thumbnailData = await ThumbnailGenerator.thumbnail(for: url)
                phase = .ready
            } catch let error as ConversionError {
                phase = .failed(error)
            } catch {
                phase = .failed(.unreadableFile)
            }
        }
    }

    func refreshEstimates() {
        guard let mediaInfo else {
            estimatedOutputBytes = 0
            return
        }
        var working = settings
        working.trim = trimEnabled ? TrimRange(start: trimStart, end: trimEnd) : nil
        if trimEnabled {
            switch validateTrim(TrimRange(start: trimStart, end: trimEnd), duration: mediaInfo.durationSeconds) {
            case .success:
                trimValidationMessage = nil
            case .failure(let error):
                trimValidationMessage = error.message
            }
        } else {
            trimValidationMessage = nil
        }
        estimatedOutputBytes = VideoConverterCore.estimatedOutputBytes(info: mediaInfo, settings: working)
    }

    var canConvert: Bool {
        guard case .ready = phase, sourceURL != nil, mediaInfo != nil else { return false }
        if trimEnabled, trimValidationMessage != nil { return false }
        return true
    }

    func startConversion() {
        guard canConvert, let sourceURL, let mediaInfo else { return }
        var working = settings
        if trimEnabled {
            guard let trim = try? validateTrim(TrimRange(start: trimStart, end: trimEnd), duration: mediaInfo.durationSeconds).get() else {
                return
            }
            working.trim = trim
        }
        let outputDir = Self.makeOutputDirectory()
        let existing = (try? FileManager.default.contentsOfDirectory(atPath: outputDir.path)) ?? []
        let name = outputFileName(
            sourceName: sourceDisplayName,
            settings: working,
            existingNames: Set(existing)
        )
        let outputURL = outputDir.appendingPathComponent(name)
        let request = ConversionRequest(sourceURL: sourceURL, settings: working, outputURL: outputURL)
        phase = .converting(progress: 0, elapsed: 0)
        let started = Date()
        conversionTask = Task {
            do {
                let result = try await engine.convert(request) { value in
                    Task { @MainActor in
                        if case .converting = self.phase {
                            self.phase = .converting(progress: value, elapsed: Date().timeIntervalSince(started))
                        }
                    }
                }
                phase = .finished(result)
            } catch let error as ConversionError {
                phase = .failed(error)
            } catch {
                phase = .failed(.exportFailed(error.localizedDescription))
            }
        }
    }

    func cancelConversion() {
        engine.cancel()
        conversionTask?.cancel()
        if case .converting = phase {
            phase = .ready
        }
    }

    func reset() {
        conversionTask?.cancel()
        engine.cancel()
        releaseSecurityScope()
        sourceURL = nil
        sourceDisplayName = ""
        mediaInfo = nil
        thumbnailData = nil
        settings = ConversionPreset.shareable1080p.defaultSettings()
        estimatedOutputBytes = 0
        trimEnabled = false
        trimValidationMessage = nil
        phase = .empty
    }

    func saveVideoToPhotos(_ url: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw ConversionError.photoLibraryDenied
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }

    private func releaseSecurityScope() {
        if securityScoped, let sourceURL {
            sourceURL.stopAccessingSecurityScopedResource()
        }
        securityScoped = false
    }

    private static func makeOutputDirectory() -> URL {
        let base = FileManager.default.temporaryDirectory
        let folder = base.appendingPathComponent("VideoConverter-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}