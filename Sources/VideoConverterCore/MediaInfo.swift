import Foundation

public struct MediaInfo: Sendable, Hashable, Equatable {
    public var durationSeconds: Double
    public var displayWidth: Int
    public var displayHeight: Int
    public var fileSizeBytes: Int64
    public var videoCodecFourCC: String
    public var frameRate: Double
    public var hasAudio: Bool
    public var containerDescription: String

    public init(
        durationSeconds: Double,
        displayWidth: Int,
        displayHeight: Int,
        fileSizeBytes: Int64,
        videoCodecFourCC: String,
        frameRate: Double,
        hasAudio: Bool,
        containerDescription: String
    ) {
        self.durationSeconds = durationSeconds
        self.displayWidth = displayWidth
        self.displayHeight = displayHeight
        self.fileSizeBytes = fileSizeBytes
        self.videoCodecFourCC = videoCodecFourCC
        self.frameRate = frameRate
        self.hasAudio = hasAudio
        self.containerDescription = containerDescription
    }

    public var hasVideo: Bool { displayWidth > 0 && displayHeight > 0 }
}