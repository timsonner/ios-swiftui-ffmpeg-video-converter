# Video Converter

Local-first SwiftUI app for iPhone that converts videos and extracts audio using Apple AVFoundation on device. No uploads, no accounts, and no third-party SDKs.

The older Xcode 14 sample in this repository used CocoaPods and FFmpegKit. FFmpegKit upstream was archived in 2025 and its binaries are no longer maintained, so that project could not build from a clean checkout. This version removes CocoaPods and FFmpegKit entirely.

## Features

- Import from Photos or the Files app
- Presets: Shareable 1080p (H.264 MP4), Compact HEVC, Audio only (M4A), and Custom
- Custom container, codec, resolution, quality, and optional audio removal
- Optional trim with validation
- On-device conversion with progress and cancel
- Before and after size comparison, in-app preview, Share, and Save to Photos for video output
- About sheet with privacy copy and version info

## Supported formats

- **Input:** Anything AVFoundation can read (common MOV, MP4, M4V, and similar containers)
- **Output:** MP4, MOV, M4V, and M4A (audio only). No MKV, WebM, AVI, GIF, or MTS export.

## Project layout

```
Package.swift
xtool.yml
Info.plist
VideoConverter.entitlements
PrivacyInfo.xcprivacy
Resources/AppIcon.png
Sources/
  VideoConverterCore/     Pure Swift conversion math and presets (Linux-testable)
  VideoConverter/         SwiftUI app, AVFoundation engine, assets
Tests/
  VideoConverterCoreTests/
```

## Build on Omarchy (xtool)

Install dependencies per [clearair-ios](https://github.com/timsonner/clearair-ios) (xtool, Swift 6, iOS 17 SDK). From the repo root:

```bash
xtool dev
```

Release-style builds follow the same `xtool.yml` as other Timsonner iOS apps (`bundleID: com.timsonner.VideoConverter`).

## Tests

Core logic runs on Linux and macOS:

```bash
swift test
```

On Linux, SwiftPM builds only `VideoConverterCore` and its tests. The SwiftUI target is included when resolving the package on Apple hosts.

## Privacy

All conversion runs on the device. Media is written under the app temporary directory and optional Photo Library add-only access. No network calls or analytics.

## Device verification

End-to-end conversion on a physical iPhone is **UNVERIFIED** until tested with `xtool` on Omarchy. CI in this environment runs `swift test` only.

## App Store notes

See `APP_STORE_CHECKLIST.md` for bundle ID, category, privacy disclosures, and entitlements.