import Foundation

public enum OutputContainer: String, CaseIterable, Codable, Sendable, Hashable {
    case mp4
    case mov
    case m4v
    case m4a

    public var fileExtension: String { rawValue }

    public var utTypeIdentifier: String {
        switch self {
        case .mp4: return "public.mpeg-4"
        case .mov: return "com.apple.quicktime-movie"
        case .m4v: return "com.apple.m4v-video"
        case .m4a: return "public.mpeg-4-audio"
        }
    }

    public var isAudioOnly: Bool { self == .m4a }
}