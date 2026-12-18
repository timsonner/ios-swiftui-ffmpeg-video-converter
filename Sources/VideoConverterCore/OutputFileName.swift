import Foundation

public func outputFileName(
    sourceName: String,
    settings: ConversionSettings,
    existingNames: Set<String>
) -> String {
    var base = sourceName
    if let dot = base.lastIndex(of: ".") {
        base = String(base[..<dot])
    }
    base = base
        .replacingOccurrences(of: "/", with: "-")
        .replacingOccurrences(of: ":", with: "-")
        .replacingOccurrences(of: "\\", with: "-")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    if base.isEmpty {
        base = "Converted"
    }
    let suffix = settings.filenameSuffix()
    let ext = settings.resolvedContainer.fileExtension
    var candidate = "\(base)-\(suffix).\(ext)"
  candidate = candidate.filter { char in
        let scalar = char.unicodeScalars.first
        let forbidden = CharacterSet(charactersIn: "<>:\"/\\|?*")
        if let scalar, forbidden.contains(scalar) { return false }
        return true
    }
    if !existingNames.contains(candidate) {
        return candidate
    }
    var counter = 2
    while true {
        let numbered = "\(base)-\(suffix) (\(counter)).\(ext)"
        if !existingNames.contains(numbered) {
            return numbered
        }
        counter += 1
    }
}