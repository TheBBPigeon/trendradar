import Foundation

enum TagNormalizer {
    /// Stable key used for grouping and lookup.
    ///
    /// NFKC + case folding + removing surrounding `#` and all whitespace.
    /// This intentionally does NOT do semantic merging: "AI" and "AI绘画"
    /// remain different tags.
    static func canonicalKey(_ raw: String) -> String {
        var value = raw.precomposedStringWithCompatibilityMapping
            .trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasPrefix("#") {
            value.removeFirst()
            value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        value = value.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "zh_CN"))
        value = value.components(separatedBy: .whitespacesAndNewlines).joined()
        return value.lowercased()
    }

    static func displayName(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " ")
    }

    static func deduplicated(_ rawTags: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in rawTags {
            let display = displayName(raw)
            let key = canonicalKey(display)
            guard !key.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(display)
        }
        return result
    }
}
