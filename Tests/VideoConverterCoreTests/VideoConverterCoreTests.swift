import XCTest
@testable import VideoConverterCore

final class ConversionPresetTests: XCTestCase {
    func testShareableDefaults() {
        let s = ConversionPreset.shareable1080p.defaultSettings()
        XCTAssertEqual(s.resolvedContainer, .mp4)
        XCTAssertEqual(s.resolvedCodec, .h264)
        XCTAssertEqual(s.resolvedResolution, .p1080)
        XCTAssertEqual(s.resolvedQuality, .balanced)
    }

    func testCompactHEVCDefaults() {
        let s = ConversionPreset.compactHEVC.defaultSettings()
        XCTAssertEqual(s.resolvedContainer, .mp4)
        XCTAssertEqual(s.resolvedCodec, .hevc)
        XCTAssertEqual(s.resolvedQuality, .compact)
    }

    func testAudioOnlyDefaults() {
        let s = ConversionPreset.audioOnlyM4A.defaultSettings()
        XCTAssertEqual(s.resolvedContainer, .m4a)
        XCTAssertTrue(s.resolvedContainer.isAudioOnly)
    }
}

final class ScalingTests: XCTestCase {
    func testLandscape1080Downscale() {
        let size = scaledSize(sourceWidth: 3840, sourceHeight: 2160, target: .p1080)
        XCTAssertEqual(size.width, 1920)
        XCTAssertEqual(size.height, 1080)
    }

    func testPortrait720() {
        let size = scaledSize(sourceWidth: 1080, sourceHeight: 1920, target: .p720)
        XCTAssertEqual(size.width, 720)
        XCTAssertEqual(size.height, 1280)
    }

    func testNoUpscale() {
        let size = scaledSize(sourceWidth: 640, sourceHeight: 360, target: .p1080)
        XCTAssertEqual(size.width, 640)
        XCTAssertEqual(size.height, 360)
    }

    func testOddDimensionsBecomeEven() {
        let size = scaledSize(sourceWidth: 1919, sourceHeight: 1079, target: .original)
        XCTAssertEqual(size.width % 2, 0)
        XCTAssertEqual(size.height % 2, 0)
    }

    func test480pLandscape() {
        let size = scaledSize(sourceWidth: 1920, sourceHeight: 1080, target: .p480)
        XCTAssertLessThanOrEqual(max(size.width, size.height), 854)
    }
}

final class BitrateTests: XCTestCase {
    func testHigherQualityIncreasesBitrate() {
        let high = estimatedVideoBitrate(width: 1920, height: 1080, frameRate: 30, codec: .h264, quality: .high)
        let compact = estimatedVideoBitrate(width: 1920, height: 1080, frameRate: 30, codec: .h264, quality: .compact)
        XCTAssertGreaterThan(high, compact)
    }

    func testOutputBytesIncludesTrim() {
        let info = MediaInfo(
            durationSeconds: 100,
            displayWidth: 1920,
            displayHeight: 1080,
            fileSizeBytes: 50_000_000,
            videoCodecFourCC: "avc1",
            frameRate: 30,
            hasAudio: true,
            containerDescription: "mp4"
        )
        let full = ConversionPreset.shareable1080p.defaultSettings()
        var trimmed = full
        trimmed.trim = TrimRange(start: 0, end: 50)
        let fullBytes = estimatedOutputBytes(info: info, settings: full)
        let halfBytes = estimatedOutputBytes(info: info, settings: trimmed)
        XCTAssertLessThan(halfBytes, fullBytes)
        XCTAssertGreaterThan(halfBytes, 0)
    }

    func testAudioOnlyEstimate() {
        let info = MediaInfo(
            durationSeconds: 60,
            displayWidth: 0,
            displayHeight: 0,
            fileSizeBytes: 10_000_000,
            videoCodecFourCC: "",
            frameRate: 0,
            hasAudio: true,
            containerDescription: "mov"
        )
        let settings = ConversionPreset.audioOnlyM4A.defaultSettings()
        let bytes = estimatedOutputBytes(info: info, settings: settings)
        XCTAssertGreaterThan(bytes, 0)
    }
}

final class TrimTests: XCTestCase {
    func testValidTrim() {
        let result = validateTrim(TrimRange(start: 1, end: 5), duration: 10)
        XCTAssertNotNil(try? result.get())
    }

    func testNegativeStart() {
        XCTAssertEqual(validateTrim(TrimRange(start: -1, end: 5), duration: 10), .failure(.negativeStart))
    }

    func testEndPastDuration() {
        XCTAssertEqual(validateTrim(TrimRange(start: 0, end: 11), duration: 10), .failure(.endBeyondDuration))
    }

    func testEndBeforeStart() {
        XCTAssertEqual(validateTrim(TrimRange(start: 5, end: 5), duration: 10), .failure(.endNotAfterStart))
    }

    func testTooShort() {
        XCTAssertEqual(validateTrim(TrimRange(start: 0, end: 0.2), duration: 10), .failure(.selectionTooShort))
    }

    func testFullLengthValid() {
        let result = validateTrim(TrimRange(start: 0, end: 10), duration: 10)
        XCTAssertNotNil(try? result.get())
    }
}

final class FileNameTests: XCTestCase {
    func testStripsExtension() {
        let settings = ConversionPreset.shareable1080p.defaultSettings()
        let name = outputFileName(sourceName: "vacation.MOV", settings: settings, existingNames: [])
        XCTAssertTrue(name.hasSuffix(".mp4"))
        XCTAssertTrue(name.contains("vacation"))
    }

    func testSanitizesSlashes() {
        let settings = ConversionPreset.shareable1080p.defaultSettings()
        let name = outputFileName(sourceName: "a/b", settings: settings, existingNames: [])
        XCTAssertFalse(name.contains("/"))
    }

    func testEmptyFallback() {
        let settings = ConversionPreset.shareable1080p.defaultSettings()
        let name = outputFileName(sourceName: ".mp4", settings: settings, existingNames: [])
        XCTAssertTrue(name.hasPrefix("Converted"))
    }

    func testCollisionNumbering() {
        let settings = ConversionPreset.compactHEVC.defaultSettings()
        let first = outputFileName(sourceName: "clip.mp4", settings: settings, existingNames: [])
        let second = outputFileName(sourceName: "clip.mp4", settings: settings, existingNames: [first])
        XCTAssertTrue(second.contains("(2)"))
    }

    func testM4AExtension() {
        let settings = ConversionPreset.audioOnlyM4A.defaultSettings()
        let name = outputFileName(sourceName: "song", settings: settings, existingNames: [])
        XCTAssertTrue(name.hasSuffix(".m4a"))
    }
}

final class FormattingTests: XCTestCase {
    func testDurationMinutes() {
        XCTAssertEqual(formatDuration(125), "2:05")
    }

    func testDurationHours() {
        XCTAssertEqual(formatDuration(3725), "1:02:05")
    }

    func testPercentSaved() {
        let summary = compareSizes(inputBytes: 1000, outputBytes: 400)
        XCTAssertEqual(summary, .saved(percent: 60))
    }

    func testLargerOutput() {
        let summary = compareSizes(inputBytes: 1000, outputBytes: 1200)
        XCTAssertEqual(summary, .larger)
    }
}