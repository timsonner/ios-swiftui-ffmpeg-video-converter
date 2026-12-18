import Foundation

public enum ConversionError: Error, Sendable, Equatable {
    case unreadableFile
    case noVideoTrack
    case unsupportedOutput
    case codecUnavailable(VideoCodecChoice)
    case exportFailed(String)
    case cancelled
    case notEnoughStorage
    case photoLibraryDenied

    public var userMessage: String {
        switch self {
        case .unreadableFile:
            return "This file could not be read. Try another video or audio file."
        case .noVideoTrack:
            return "No video track was found in this file."
        case .unsupportedOutput:
            return "This output format is not supported for the selected source."
        case .codecUnavailable(let codec):
            let name = codec == .hevc ? "HEVC" : "H.264"
            return "\(name) encoding is not available on this device."
        case .exportFailed(let detail):
            return "Conversion failed: \(detail)"
        case .cancelled:
            return "Conversion was cancelled."
        case .notEnoughStorage:
            return "Not enough free storage to save the converted file."
        case .photoLibraryDenied:
            return "Photo library access was denied. Enable it in Settings to save videos."
        }
    }
}