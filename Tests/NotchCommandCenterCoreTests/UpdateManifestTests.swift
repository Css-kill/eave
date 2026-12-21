import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Update manifest")
struct UpdateManifestTests {
    @Test("detects newer semantic version")
    func detectsNewerSemanticVersion() {
        let manifest = ReleaseManifest(
            version: "1.2.0",
            downloadURL: URL(string: "https://example.com/app.dmg")!,
            releaseNotes: "Bug fixes"
        )

        #expect(manifest.isNewer(than: "1.1.9"))
        #expect(manifest.isNewer(than: "1.2.0") == false)
        #expect(manifest.isNewer(than: "1.3.0") == false)
    }

    @Test("ranks a final release above its prereleases")
    func ranksFinalReleaseAbovePrereleases() {
        let manifest = ReleaseManifest(
            version: "0.1.0",
            downloadURL: URL(string: "https://example.com/app.dmg")!,
            releaseNotes: "First stable release"
        )

        #expect(manifest.isNewer(than: "0.1.0-beta.2"))
        #expect(manifest.isNewer(than: "0.1.0-rc.1"))
        #expect(manifest.isNewer(than: "0.1.0") == false)
        #expect(manifest.isNewer(than: "0.1.1-beta.1") == false)
    }

    @Test("orders prerelease identifiers per semantic versioning")
    func ordersPrereleaseIdentifiersPerSemanticVersioning() {
        let beta2 = ReleaseManifest(
            version: "0.1.0-beta.2",
            downloadURL: URL(string: "https://example.com/app.dmg")!,
            releaseNotes: "Beta 2"
        )

        #expect(beta2.isNewer(than: "0.1.0-beta.1"))
        #expect(beta2.isNewer(than: "0.1.0-alpha.9"))
        #expect(beta2.isNewer(than: "0.1.0-beta.2") == false)
        #expect(beta2.isNewer(than: "0.1.0-beta.10") == false)
        #expect(beta2.isNewer(than: "0.1.0") == false)
        #expect(beta2.isNewer(than: "0.0.9"))
        #expect(beta2.isNewer(than: "v0.1.0-beta.1"))
    }

    @Test("decodes release manifest JSON")
    func decodesReleaseManifestJSON() throws {
        let data = """
        {
          "version": "2.0.1",
          "downloadURL": "https://example.com/Eave.dmg",
          "releaseNotes": "Today module and diagnostics updates",
          "sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        }
        """.data(using: .utf8)!

        let manifest = try JSONDecoder().decode(ReleaseManifest.self, from: data)

        #expect(manifest.version == "2.0.1")
        #expect(manifest.downloadURL.lastPathComponent == "Eave.dmg")
        #expect(manifest.sha256 == "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
    }

    @Test("validates update feed and download security requirements")
    func validatesUpdateSecurityRequirements() {
        #expect(UpdateSecurityPolicy.acceptsFeedURL(URL(string: "https://example.com/release.json")!))
        #expect(!UpdateSecurityPolicy.acceptsFeedURL(URL(string: "http://example.com/release.json")!))

        let secureManifest = ReleaseManifest(
            version: "2.0.1",
            downloadURL: URL(string: "https://example.com/Eave.dmg")!,
            releaseNotes: "Beta",
            sha256: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        )
        #expect(UpdateSecurityPolicy.validationError(for: secureManifest) == nil)

        let insecureManifest = ReleaseManifest(
            version: "2.0.1",
            downloadURL: URL(string: "http://example.com/Eave.dmg")!,
            releaseNotes: "Beta",
            sha256: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
        )
        #expect(UpdateSecurityPolicy.validationError(for: insecureManifest) == .insecureDownloadURL)

        let missingDigestManifest = ReleaseManifest(
            version: "2.0.1",
            downloadURL: URL(string: "https://example.com/Eave.dmg")!,
            releaseNotes: "Beta",
            sha256: nil
        )
        #expect(UpdateSecurityPolicy.validationError(for: missingDigestManifest) == .missingSHA256)
    }

    @Test("computes SHA256 digest for update files")
    func computesSHA256DigestForUpdateFiles() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("NotchHubUpdateManifestTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("payload.txt")
        try Data("notch hub".utf8).write(to: file)

        #expect(try UpdateSecurityPolicy.sha256HexDigest(for: file) == "6a7a31adb9165e69c9e07e90bec42ac83963dc97a8d4d7294dfd465430c074c7")
    }

    @Test("plans a Downloads-safe update filename")
    func plansDownloadsSafeUpdateFilename() {
        let directory = URL(fileURLWithPath: "/Users/example/Downloads", isDirectory: true)
        let manifest = ReleaseManifest(
            version: "2.0/beta 1",
            downloadURL: URL(string: "https://example.com/download")!,
            releaseNotes: "Beta"
        )

        #expect(manifest.downloadFileName == "Eave-2.0-beta-1.dmg")
        #expect(manifest.downloadDestination(in: directory).path == "/Users/example/Downloads/Eave-2.0-beta-1.dmg")
    }

    @Test("preserves explicit update archive extension")
    func preservesExplicitUpdateArchiveExtension() {
        let manifest = ReleaseManifest(
            version: "../",
            downloadURL: URL(string: "https://example.com/Eave.pkg")!,
            releaseNotes: "Package"
        )

        #expect(manifest.downloadFileName == "Eave-unknown.pkg")
    }
}
