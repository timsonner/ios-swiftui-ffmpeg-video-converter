import Foundation

public struct ConversionRequest: Sendable {
    public var sourceURL: URL
    public var settings: ConversionSettings
    public var outputURL: URL

    public init(sourceURL: URL, settings: ConversionSettings, outputURL: URL) {
        self.sourceURL = sourceURL
        self.settings = settings
        self.outputURL = outputURL
    }
}

public struct ConversionResult: Sendable, Equatable {
    public var outputURL: URL
    public var outputByteSize: Int64
    public var elapsedSeconds: Double
    public var outputInfo: MediaInfo

    public init(outputURL: URL, outputByteSize: Int64, elapsedSeconds: Double, outputInfo: MediaInfo) {
        self.outputURL = outputURL
        self.outputByteSize = outputByteSize
        self.elapsedSeconds = elapsedSeconds
        self.outputInfo = outputInfo
    }
}