import Foundation

public struct ConversionSettings: Sendable, Hashable, Codable {
    public var preset: ConversionPreset
    public var container: OutputContainer
    public var codec: VideoCodecChoice
    public var resolution: ResolutionPreset
    public var quality: QualityPreset
    public var audioBitrate: Int
    public var trim: TrimRange?
    public var removeAudio: Bool

    public init(
        preset: ConversionPreset,
        container: OutputContainer,
        codec: VideoCodecChoice,
        resolution: ResolutionPreset,
        quality: QualityPreset,
        audioBitrate: Int,
        trim: TrimRange?,
        removeAudio: Bool
    ) {
        self.preset = preset
        self.container = container
        self.codec = codec
        self.resolution = resolution
        self.quality = quality
        self.audioBitrate = audioBitrate
        self.trim = trim
        self.removeAudio = removeAudio
    }

    public var resolvedContainer: OutputContainer {
        if preset == .audioOnlyM4A { return .m4a }
        return container
    }

    public var resolvedCodec: VideoCodecChoice {
        if preset == .audioOnlyM4A { return .h264 }
        if preset == .shareable1080p { return .h264 }
        if preset == .compactHEVC { return .hevc }
        return codec
    }

    public var resolvedResolution: ResolutionPreset {
        if preset == .audioOnlyM4A { return .original }
        if preset == .shareable1080p || preset == .compactHEVC { return .p1080 }
        return resolution
    }

    public var resolvedQuality: QualityPreset {
        if preset == .shareable1080p { return .balanced }
        if preset == .compactHEVC { return .compact }
        return quality
    }

    public func scaledOutputSize(from info: MediaInfo) -> (width: Int, height: Int) {
        if resolvedContainer.isAudioOnly {
            return (0, 0)
        }
        return scaledSize(
            sourceWidth: info.displayWidth,
            sourceHeight: info.displayHeight,
            target: resolvedResolution
        )
    }

    public func effectiveDuration(fullDuration: Double) -> Double {
        if let trim {
            return max(trim.end - trim.start, 0)
        }
        return fullDuration
    }

    public func filenameSuffix() -> String {
        switch preset {
        case .shareable1080p: return "1080p"
        case .compactHEVC: return "HEVC-1080p"
        case .audioOnlyM4A: return "Audio"
        case .custom: return resolvedResolution.label
        }
    }
}