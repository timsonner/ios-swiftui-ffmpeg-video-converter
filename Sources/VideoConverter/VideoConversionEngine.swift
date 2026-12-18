import Foundation
import VideoConverterCore

protocol VideoConversionEngine: Sendable {
    func probe(_ url: URL) async throws -> MediaInfo
    func convert(
        _ request: ConversionRequest,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> ConversionResult
    func cancel()
}

enum ConversionEngineFactory {
    static func makeDefaultEngine() -> any VideoConversionEngine {
        AVFoundationConversionEngine()
    }
}