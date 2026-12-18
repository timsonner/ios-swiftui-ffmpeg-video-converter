import Foundation

public enum ResolutionPreset: String, CaseIterable, Codable, Sendable, Hashable {
    case original
    case uhd4K
    case p1080
    case p720
    case p480

    public var longSidePixels: Int? {
        switch self {
        case .original: return nil
        case .uhd4K: return 3840
        case .p1080: return 1920
        case .p720: return 1280
        case .p480: return 854
        }
    }

    public var label: String {
        switch self {
        case .original: return "Original"
        case .uhd4K: return "4K"
        case .p1080: return "1080p"
        case .p720: return "720p"
        case .p480: return "480p"
        }
    }
}

public func scaledSize(sourceWidth: Int, sourceHeight: Int, target: ResolutionPreset) -> (width: Int, height: Int) {
    let evenSource = (makeEven(sourceWidth), makeEven(sourceHeight))
    guard let longBound = target.longSidePixels else {
        return evenSource
    }
    let longSide = max(evenSource.0, evenSource.1)
    if longSide <= longBound {
        return evenSource
    }
    let scale = Double(longBound) / Double(longSide)
    let w = makeEven(Int((Double(evenSource.0) * scale).rounded()))
    let h = makeEven(Int((Double(evenSource.1) * scale).rounded()))
    return (max(w, 2), max(h, 2))
}

func makeEven(_ value: Int) -> Int {
    let v = max(value, 2)
    return v % 2 == 0 ? v : v - 1
}