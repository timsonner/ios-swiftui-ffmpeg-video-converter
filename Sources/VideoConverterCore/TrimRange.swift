import Foundation

public struct TrimRange: Sendable, Hashable, Codable {
    public var start: Double
    public var end: Double

    public init(start: Double, end: Double) {
        self.start = start
        self.end = end
    }
}

public enum TrimValidationError: Error, Equatable, Sendable {
    case negativeStart
    case endBeyondDuration
    case endNotAfterStart
    case selectionTooShort

    public var message: String {
        switch self {
        case .negativeStart: return "Trim start cannot be negative."
        case .endBeyondDuration: return "Trim end extends past the video duration."
        case .endNotAfterStart: return "Trim end must be after trim start."
        case .selectionTooShort: return "Select at least 0.5 seconds to convert."
        }
    }
}

public func validateTrim(_ trim: TrimRange, duration: Double) -> Result<TrimRange, TrimValidationError> {
    let epsilon = 0.05
    if trim.start < -epsilon {
        return .failure(.negativeStart)
    }
    if trim.end > duration + epsilon {
        return .failure(.endBeyondDuration)
    }
    if trim.end <= trim.start + epsilon {
        return .failure(.endNotAfterStart)
    }
    if trim.end - trim.start < 0.5 - epsilon {
        return .failure(.selectionTooShort)
    }
    return .success(trim)
}