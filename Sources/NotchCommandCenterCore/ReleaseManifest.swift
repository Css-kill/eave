import Foundation

public struct ReleaseManifest: Codable, Equatable, Sendable {
    public var version: String
    public var downloadURL: URL
    public var releaseNotes: String
    public var sha256: String?

    public init(version: String, downloadURL: URL, releaseNotes: String, sha256: String? = nil) {
        self.version = version
        self.downloadURL = downloadURL
        self.releaseNotes = releaseNotes
        self.sha256 = sha256
    }

    enum CodingKeys: String, CodingKey {
        case version
        case downloadURL
        case releaseNotes
        case sha256
    }

    public func isNewer(than currentVersion: String) -> Bool {
        compare(version, currentVersion) == .orderedDescending
    }

    public var downloadFileName: String {
        let extensionName = downloadURL.pathExtension.isEmpty ? "dmg" : downloadURL.pathExtension
        return "Eave-\(sanitizedVersion).\(extensionName)"
    }

    public func downloadDestination(in directory: URL) -> URL {
        directory.appendingPathComponent(downloadFileName, isDirectory: false)
    }

    public var normalizedSHA256: String? {
        guard let sha256 else { return nil }
        let normalized = sha256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard normalized.count == 64, normalized.allSatisfy(\.isHexDigit) else { return nil }
        return normalized
    }

    private func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = SemanticVersion(lhs)
        let right = SemanticVersion(rhs)
        let count = max(left.release.count, right.release.count)

        for index in 0..<count {
            let leftValue = index < left.release.count ? left.release[index] : 0
            let rightValue = index < right.release.count ? right.release[index] : 0
            if leftValue > rightValue {
                return .orderedDescending
            }
            if leftValue < rightValue {
                return .orderedAscending
            }
        }
        return SemanticVersion.comparePrerelease(left.prerelease, right.prerelease)
    }

    private struct SemanticVersion {
        var release: [Int]
        var prerelease: [Substring]

        init(_ string: String) {
            let trimmed = string.hasPrefix("v") || string.hasPrefix("V")
                ? String(string.dropFirst())
                : string
            let parts = trimmed.split(separator: "-", maxSplits: 1)
            let releasePart = parts.first ?? ""
            release = releasePart.split(separator: ".").map { Int($0) ?? 0 }
            prerelease = parts.count > 1 ? parts[1].split(separator: ".") : []
        }

        // SemVer §11: a version without a prerelease outranks one with it;
        // numeric identifiers compare numerically and rank below alphanumeric.
        static func comparePrerelease(_ lhs: [Substring], _ rhs: [Substring]) -> ComparisonResult {
            if lhs.isEmpty || rhs.isEmpty {
                if lhs.isEmpty && rhs.isEmpty { return .orderedSame }
                return lhs.isEmpty ? .orderedDescending : .orderedAscending
            }

            for (left, right) in zip(lhs, rhs) {
                let result: ComparisonResult
                switch (Int(left), Int(right)) {
                case (let leftNumber?, let rightNumber?):
                    result = leftNumber == rightNumber
                        ? .orderedSame
                        : (leftNumber < rightNumber ? .orderedAscending : .orderedDescending)
                case (.some, .none):
                    result = .orderedAscending
                case (.none, .some):
                    result = .orderedDescending
                case (.none, .none):
                    result = left == right
                        ? .orderedSame
                        : (left < right ? .orderedAscending : .orderedDescending)
                }
                if result != .orderedSame {
                    return result
                }
            }

            if lhs.count == rhs.count { return .orderedSame }
            return lhs.count < rhs.count ? .orderedAscending : .orderedDescending
        }
    }

    private var sanitizedVersion: String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let scalars = version.unicodeScalars.map { scalar in
            allowed.contains(scalar) ? Character(scalar) : "-"
        }
        let sanitized = String(scalars).trimmingCharacters(in: CharacterSet(charactersIn: ".-_"))
        return sanitized.isEmpty ? "unknown" : sanitized
    }
}
