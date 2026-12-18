import Foundation

public func formatByteCount(_ bytes: Int64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file
    return formatter.string(fromByteCount: bytes)
}

public func formatDuration(_ seconds: Double) -> String {
    let total = max(0, Int(seconds.rounded()))
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    let secs = total % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, secs)
    }
    return String(format: "%d:%02d", minutes, secs)
}

public func percentSaved(inputBytes: Int64, outputBytes: Int64) -> Double? {
    guard inputBytes > 0 else { return nil }
    let saved = Double(inputBytes - outputBytes) / Double(inputBytes) * 100.0
    return saved
}

public enum SizeComparisonSummary: Sendable, Equatable {
    case saved(percent: Double)
    case larger

    public var accessibilityLabel: String {
        switch self {
        case .saved(let percent):
            return String(format: "Output is %.0f percent smaller than the original", percent)
        case .larger:
            return "Output is larger than the original"
        }
    }

    public var displayText: String {
        switch self {
        case .saved(let percent):
            return String(format: "%.0f%% smaller", max(0, percent))
        case .larger:
            return "Larger than original"
        }
    }
}

public func compareSizes(inputBytes: Int64, outputBytes: Int64) -> SizeComparisonSummary {
    if let percent = percentSaved(inputBytes: inputBytes, outputBytes: outputBytes), percent >= 0 {
        return .saved(percent: percent)
    }
    return .larger
}