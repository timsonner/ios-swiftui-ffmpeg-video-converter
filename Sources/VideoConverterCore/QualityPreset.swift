import Foundation

public enum QualityPreset: String, CaseIterable, Codable, Sendable, Hashable {
    case high
    case balanced
    case compact

    func bitsPerPixelFactor(for codec: VideoCodecChoice) -> Double {
        switch (codec, self) {
        case (.h264, .high): return 0.14
        case (.h264, .balanced): return 0.10
        case (.h264, .compact): return 0.06
        case (.hevc, .high): return 0.10
        case (.hevc, .balanced): return 0.07
        case (.hevc, .compact): return 0.045
        }
    }
}

public func estimatedVideoBitrate(
    width: Int,
    height: Int,
    frameRate: Double,
    codec: VideoCodecChoice,
    quality: QualityPreset
) -> Int {
    let pixels = Double(width * height)
    let fps = max(frameRate, 24)
    let bpp = quality.bitsPerPixelFactor(for: codec)
    let bits = pixels * fps * bpp
    return max(Int(bits.rounded()), 200_000)
}

public let defaultAudioBitrate = 128_000

public func estimatedOutputBytes(info: MediaInfo, settings: ConversionSettings) -> Int64 {
    let duration = settings.effectiveDuration(fullDuration: info.durationSeconds)
    if settings.resolvedContainer.isAudioOnly || settings.removeAudio && settings.preset == .audioOnlyM4A {
        let audioRate = settings.audioBitrate
        return Int64((Double(audioRate) * duration / 8.0 * 1.05).rounded())
    }
    if settings.removeAudio {
        let size = settings.scaledOutputSize(from: info)
        let videoRate = estimatedVideoBitrate(
            width: size.width,
            height: size.height,
            frameRate: info.frameRate,
            codec: settings.resolvedCodec,
            quality: settings.resolvedQuality
        )
        return Int64((Double(videoRate) * duration / 8.0 * 1.08).rounded())
    }
    let size = settings.scaledOutputSize(from: info)
    let videoRate = estimatedVideoBitrate(
        width: size.width,
        height: size.height,
        frameRate: info.frameRate,
        codec: settings.resolvedCodec,
        quality: settings.resolvedQuality
    )
    let audioRate = settings.removeAudio ? 0 : settings.audioBitrate
    let totalRate = videoRate + audioRate
    return Int64((Double(totalRate) * duration / 8.0 * 1.08).rounded())
}