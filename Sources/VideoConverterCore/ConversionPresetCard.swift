import Foundation

public enum ConversionPreset: String, CaseIterable, Codable, Sendable, Hashable {
    case shareable1080p
    case compactHEVC
    case audioOnlyM4A
    case custom

    public var title: String {
        switch self {
        case .shareable1080p: return "Shareable 1080p"
        case .compactHEVC: return "Compact HEVC"
        case .audioOnlyM4A: return "Audio only"
        case .custom: return "Custom"
        }
    }

    public var description: String {
        switch self {
        case .shareable1080p:
            return "H.264 MP4 at 1080p, balanced quality for sharing."
        case .compactHEVC:
            return "HEVC MP4 at 1080p, smaller file size."
        case .audioOnlyM4A:
            return "Extract AAC audio to M4A."
        case .custom:
            return "Pick container, codec, resolution, and quality."
        }
    }

    public var symbolName: String {
        switch self {
        case .shareable1080p: return "square.and.arrow.up"
        case .compactHEVC: return "arrow.down.right.and.arrow.up.left"
        case .audioOnlyM4A: return "waveform"
        case .custom: return "slider.horizontal.3"
        }
    }

    public func defaultSettings() -> ConversionSettings {
        switch self {
        case .shareable1080p:
            return ConversionSettings(
                preset: self,
                container: .mp4,
                codec: .h264,
                resolution: .p1080,
                quality: .balanced,
                audioBitrate: defaultAudioBitrate,
                trim: nil,
                removeAudio: false
            )
        case .compactHEVC:
            return ConversionSettings(
                preset: self,
                container: .mp4,
                codec: .hevc,
                resolution: .p1080,
                quality: .compact,
                audioBitrate: 96_000,
                trim: nil,
                removeAudio: false
            )
        case .audioOnlyM4A:
            return ConversionSettings(
                preset: self,
                container: .m4a,
                codec: .h264,
                resolution: .original,
                quality: .balanced,
                audioBitrate: defaultAudioBitrate,
                trim: nil,
                removeAudio: false
            )
        case .custom:
            return ConversionSettings(
                preset: self,
                container: .mp4,
                codec: .h264,
                resolution: .p1080,
                quality: .balanced,
                audioBitrate: defaultAudioBitrate,
                trim: nil,
                removeAudio: false
            )
        }
    }
}