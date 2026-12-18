import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

enum ThumbnailGenerator {
    static func thumbnail(for url: URL) async -> Data? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)
        do {
            let cgImage = try await generator.image(at: .zero).image
            #if canImport(UIKit)
            return UIImage(cgImage: cgImage).pngData()
            #else
            return nil
            #endif
        } catch {
            return nil
        }
    }
}