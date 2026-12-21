import CryptoKit
import Foundation

public enum UpdateSecurityError: String, LocalizedError, Equatable, Sendable {
    case insecureFeedURL
    case insecureDownloadURL
    case missingSHA256
    case invalidSHA256
    case sha256Mismatch

    public var errorDescription: String? {
        switch self {
        case .insecureFeedURL:
            return "Update feed must use HTTPS."
        case .insecureDownloadURL:
            return "Update download must use HTTPS."
        case .missingSHA256:
            return "Release manifest is missing a SHA-256 digest."
        case .invalidSHA256:
            return "Release manifest has an invalid SHA-256 digest."
        case .sha256Mismatch:
            return "Downloaded update failed SHA-256 verification."
        }
    }
}

public enum UpdateSecurityPolicy {
    public static func acceptsFeedURL(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https"
    }

    public static func validationError(for manifest: ReleaseManifest) -> UpdateSecurityError? {
        guard manifest.downloadURL.scheme?.lowercased() == "https" else {
            return .insecureDownloadURL
        }
        guard let digest = manifest.normalizedSHA256 else {
            return manifest.sha256 == nil ? .missingSHA256 : .invalidSHA256
        }
        return digest.count == 64 ? nil : .invalidSHA256
    }

    public static func verifyDownloadedFile(_ fileURL: URL, manifest: ReleaseManifest) throws {
        if let error = validationError(for: manifest) {
            throw error
        }
        guard try sha256HexDigest(for: fileURL) == manifest.normalizedSHA256 else {
            throw UpdateSecurityError.sha256Mismatch
        }
    }

    public static func sha256HexDigest(for fileURL: URL) throws -> String {
        let data = try Data(contentsOf: fileURL)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
