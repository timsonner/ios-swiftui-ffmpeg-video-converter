import AVKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VideoConverterCore

struct ContentView: View {
    @State private var model = ConverterModel()
    @State private var showAbout = false
    @State private var showFileImporter = false
    @State private var photoItem: PhotosPickerItem?
    @State private var saveAlert: SaveAlert?
    @State private var selectionTrigger = false
    @State private var successTrigger = false
    @State private var errorTrigger = false
    @State private var photoImportTempURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    content
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .brandNavBar()
            .toolbar {
                BrandToolbarItem(placement: .topBarLeading) {
                    BrandNavTile()
                }
                BrandToolbarItem(placement: .principal) {
                    BrandNavTitle(title: "Video Converter")
                }
                BrandToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAbout = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .buttonStyle(BrandCircleButtonStyle())
                    .accessibilityLabel("About and settings")
                }
            }
            .sheet(isPresented: $showAbout) {
                AboutSheet()
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.movie, .audiovisualContent],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    removePhotoImportTemp()
                    model.loadSource(from: url, displayName: url.lastPathComponent)
                    selectionTrigger.toggle()
                case .failure:
                    model.phase = .failed(.unreadableFile)
                    errorTrigger.toggle()
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let movie = try? await item.loadTransferable(type: PhotoMovie.self) {
                        removePhotoImportTemp()
                        photoImportTempURL = movie.url
                        model.loadSource(from: movie.url, displayName: movie.filename)
                        selectionTrigger.toggle()
                    }
                }
            }
            .alert(item: $saveAlert) { alert in
                Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
            }
            .sensoryFeedback(.selection, trigger: selectionTrigger)
            .sensoryFeedback(.success, trigger: successTrigger)
            .sensoryFeedback(.error, trigger: errorTrigger)
        }
        .tint(BrandChrome.tint)
    }

    private func clearSelection() {
        removePhotoImportTemp()
        photoItem = nil
        model.reset()
    }

    private func removePhotoImportTemp() {
        guard let photoImportTempURL else { return }
        try? FileManager.default.removeItem(at: photoImportTempURL)
        self.photoImportTempURL = nil
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .empty:
            emptyState
        case .loading:
            loadingState
        case .ready:
            readyState
        case .converting(let progress, let elapsed):
            convertingState(progress: progress, elapsed: elapsed)
        case .finished(let result):
            finishedState(result: result)
        case .failed(let error):
            failedState(error: error)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 24) {
            ContentUnavailableView {
                Label("No video yet", systemImage: "film")
            } description: {
                Text("Pick a video from Photos or Files. Conversion stays on this iPhone.")
            }
            VStack(spacing: 12) {
                PhotosPicker(selection: $photoItem, matching: .videos) {
                    Label("Choose from Photos", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                Button {
                    showFileImporter = true
                } label: {
                    Label("Browse Files", systemImage: "folder")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding(.top, 24)
    }

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(model.sourceDisplayName)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private var readyState: some View {
        VStack(spacing: 20) {
            if let info = model.mediaInfo {
                SourceCard(
                    name: model.sourceDisplayName,
                    info: info,
                    thumbnailData: model.thumbnailData
                )
            }
            PresetGrid(
                selected: model.settings.preset,
                mediaInfo: model.mediaInfo,
                trimEnabled: model.trimEnabled,
                trimStart: model.trimStart,
                trimEnd: model.trimEnd
            ) { preset in
                model.selectPreset(preset)
                selectionTrigger.toggle()
            }
            if model.settings.preset == .custom {
                CustomSettingsCard(settings: $model.settings) {
                    model.refreshEstimates()
                }
            }
            if model.settings.preset != .audioOnlyM4A {
                TrimCard(
                    enabled: $model.trimEnabled,
                    start: $model.trimStart,
                    end: $model.trimEnd,
                    duration: model.mediaInfo?.durationSeconds ?? 0,
                    validationMessage: model.trimValidationMessage
                ) {
                    model.refreshEstimates()
                }
            }
            Button {
                model.startConversion()
            } label: {
                Text("Convert")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!model.canConvert)
        }
    }

    private func convertingState(progress: Double, elapsed: TimeInterval) -> some View {
        VStack(spacing: 20) {
            ProgressView(value: progress)
                .accessibilityLabel("Converting")
                .accessibilityValue("\(Int(progress * 100)) percent")
            Text("Converting, \(Int(progress * 100))%")
                .font(.headline)
            Text("Elapsed \(formatDuration(elapsed))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button(role: .destructive) {
                model.cancelConversion()
            } label: {
                Text("Cancel")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(.vertical, 32)
    }

    private func finishedState(result: ConversionResult) -> some View {
        VStack(spacing: 20) {
            if let info = model.mediaInfo {
                SizeComparisonBar(
                    inputBytes: info.fileSizeBytes,
                    outputBytes: result.outputByteSize
                )
            }
            VideoPlayer(player: AVPlayer(url: result.outputURL))
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityLabel("Video preview")
            ShareLink(item: result.outputURL) {
                Label("Share converted file", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            if !model.settings.resolvedContainer.isAudioOnly {
                Button {
                    Task {
                        do {
                            try await model.saveVideoToPhotos(result.outputURL)
                            saveAlert = SaveAlert(title: "Saved", message: "The video was added to your photo library.")
                            successTrigger.toggle()
                        } catch let error as ConversionError {
                            saveAlert = SaveAlert(title: "Could not save", message: error.userMessage)
                            errorTrigger.toggle()
                        } catch {
                            saveAlert = SaveAlert(title: "Could not save", message: error.localizedDescription)
                            errorTrigger.toggle()
                        }
                    }
                } label: {
                    Label("Save to Photos", systemImage: "photo.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else {
                Text("Audio files save best via Share or Files. Photos stores videos, not standalone audio.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                clearSelection()
            } label: {
                Text("Convert another")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .onAppear {
            successTrigger.toggle()
        }
    }

    private func failedState(error: ConversionError) -> some View {
        VStack(spacing: 16) {
            ContentUnavailableView {
                Label("Conversion failed", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.userMessage)
            }
            HStack(spacing: 12) {
                Button("Retry") {
                    model.phase = .ready
                }
                .buttonStyle(.borderedProminent)
                Button("Choose another file") {
                    clearSelection()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 24)
    }
}

private struct SaveAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

struct SourceCard: View {
    let name: String
    let info: MediaInfo
    let thumbnailData: Data?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                thumbnail
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("\(formatDuration(info.durationSeconds)) · \(info.displayWidth)×\(info.displayHeight)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(formatByteCount(info.fileSizeBytes)) · \(info.videoCodecFourCC) · \(Int(info.frameRate.rounded())) fps")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var thumbnail: some View {
        #if canImport(UIKit)
        if let thumbnailData, let image = UIImage(data: thumbnailData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(BrandChrome.tint.opacity(0.15))
                .frame(width: 72, height: 72)
                .overlay(Image(systemName: "film").foregroundStyle(BrandChrome.tint))
        }
        #else
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(BrandChrome.tint.opacity(0.15))
            .frame(width: 72, height: 72)
        #endif
    }
}

struct PresetGrid: View {
    let selected: ConversionPreset
    let mediaInfo: MediaInfo?
    let trimEnabled: Bool
    let trimStart: Double
    let trimEnd: Double
    let onSelect: (ConversionPreset) -> Void

    private let presets: [ConversionPreset] = [.shareable1080p, .compactHEVC, .audioOnlyM4A, .custom]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(presets, id: \.self) { preset in
                Button {
                    onSelect(preset)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: preset.symbolName)
                            .font(.title3)
                            .foregroundStyle(BrandChrome.tint)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.title)
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text(preset.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                            if let mediaInfo {
                                let bytes = estimateBytes(for: preset, info: mediaInfo)
                                Text("Est. \(formatByteCount(bytes))")
                                    .font(.caption2)
                                    .foregroundStyle(preset == selected ? BrandChrome.tint : .secondary)
                            }
                        }
                        Spacer()
                        if preset == selected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(BrandChrome.tint)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(preset == selected ? BrandChrome.tint.opacity(0.12) : Color(uiColor: .secondarySystemGroupedBackground))
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(preset.title)
                .accessibilityAddTraits(preset == selected ? .isSelected : [])
            }
        }
    }

    private func estimateBytes(for preset: ConversionPreset, info: MediaInfo) -> Int64 {
        var s = preset.defaultSettings()
        if trimEnabled {
            s.trim = TrimRange(start: trimStart, end: trimEnd)
        }
        return estimatedOutputBytes(info: info, settings: s)
    }
}

struct CustomSettingsCard: View {
    @Binding var settings: ConversionSettings
    var onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Custom options")
                .font(.headline)
            Picker("Container", selection: $settings.container) {
                ForEach([OutputContainer.mp4, .mov, .m4v, .m4a], id: \.self) { c in
                    Text(c.rawValue.uppercased()).tag(c)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Output container")
            .accessibilityValue(settings.container.rawValue.uppercased())
            Picker("Codec", selection: $settings.codec) {
                Text("H.264").tag(VideoCodecChoice.h264)
                Text("HEVC").tag(VideoCodecChoice.hevc)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Video codec")
            .accessibilityValue(settings.codec == .hevc ? "HEVC" : "H.264")
            Picker("Resolution", selection: $settings.resolution) {
                ForEach(ResolutionPreset.allCases, id: \.self) { r in
                    Text(r.label).tag(r)
                }
            }
            .accessibilityLabel("Output resolution")
            .accessibilityValue(settings.resolution.label)
            Picker("Quality", selection: $settings.quality) {
                Text("High").tag(QualityPreset.high)
                Text("Balanced").tag(QualityPreset.balanced)
                Text("Compact").tag(QualityPreset.compact)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Quality")
            .accessibilityValue(qualityLabel(settings.quality))
            Toggle("Remove audio track", isOn: $settings.removeAudio)
                .accessibilityLabel("Remove audio track")
                .accessibilityValue(settings.removeAudio ? "On" : "Off")
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onChange(of: settings.container) { _, _ in onChange() }
        .onChange(of: settings.codec) { _, _ in onChange() }
        .onChange(of: settings.resolution) { _, _ in onChange() }
        .onChange(of: settings.quality) { _, _ in onChange() }
        .onChange(of: settings.removeAudio) { _, _ in onChange() }
    }

    private func qualityLabel(_ quality: QualityPreset) -> String {
        switch quality {
        case .high: return "High"
        case .balanced: return "Balanced"
        case .compact: return "Compact"
        }
    }
}

struct TrimCard: View {
    @Binding var enabled: Bool
    @Binding var start: Double
    @Binding var end: Double
    let duration: Double
    let validationMessage: String?
    var onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Trim clip", isOn: $enabled)
                .accessibilityLabel("Trim clip")
                .accessibilityValue(enabled ? "On" : "Off")
            if enabled {
                VStack(alignment: .leading) {
                    Text("Start \(formatDuration(start))")
                    Slider(value: $start, in: 0...max(end - 0.5, 0))
                        .accessibilityLabel("Trim start")
                        .accessibilityValue(formatDuration(start))
                }
                VStack(alignment: .leading) {
                    Text("End \(formatDuration(end))")
                    Slider(value: $end, in: min(start + 0.5, duration)...duration)
                        .accessibilityLabel("Trim end")
                        .accessibilityValue(formatDuration(end))
                }
                if let validationMessage {
                    Text(validationMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .accessibilityLabel(validationMessage)
                }
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onChange(of: enabled) { _, _ in onChange() }
        .onChange(of: start) { _, _ in onChange() }
        .onChange(of: end) { _, _ in onChange() }
    }
}

struct SizeComparisonBar: View {
    let inputBytes: Int64
    let outputBytes: Int64

    var body: some View {
        let summary = compareSizes(inputBytes: inputBytes, outputBytes: outputBytes)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Before: \(formatByteCount(inputBytes))")
                Spacer()
                Text("After: \(formatByteCount(outputBytes))")
            }
            .font(.subheadline)
            Text(summary.displayText)
                .font(.headline)
                .foregroundStyle(BrandChrome.tint)
            GeometryReader { geo in
                let ratio = min(Double(outputBytes) / Double(max(inputBytes, 1)), 1)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.gray.opacity(0.2))
                    Capsule()
                        .fill(BrandChrome.tint)
                        .frame(width: geo.size.width * ratio)
                }
            }
            .frame(height: 8)
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityLabel(summary.accessibilityLabel)
    }
}

struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss

  var versionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    BrandNavTile(size: 56)
                    Text("Video Converter")
                        .font(.system(.title2, design: .rounded).weight(.semibold))
                    Text("Version \(versionString)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("All conversion happens on this iPhone. Your videos are never uploaded.")
                        .multilineTextAlignment(.center)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Supported outputs")
                            .font(.headline)
                        Text("MP4, MOV, M4V, and M4A (audio only). Inputs are any format AVFoundation can read.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Encoding uses Apple AVFoundation on device. A future FFmpeg backend may plug in behind the same engine protocol.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(24)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct PhotoMovie: Transferable {
    let url: URL
    let filename: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("import-\(UUID().uuidString).mov")
            try FileManager.default.copyItem(at: received.file, to: dest)
            return PhotoMovie(url: dest, filename: received.file.lastPathComponent)
        }
    }
}

#if canImport(UIKit)
import UIKit
#endif