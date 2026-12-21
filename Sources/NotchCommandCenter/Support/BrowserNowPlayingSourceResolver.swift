import AppKit
import Foundation
import NotchCommandCenterCore

enum BrowserNowPlayingSourceResolver {
    private struct BrowserTab: Equatable {
        var windowIndex: Int
        var tabIndex: Int
        var title: String
    }

    private static let chromeBundleIdentifier = "com.google.Chrome"
    private static let chromeDisplayName = "Google Chrome"

    static func chromeSnapshot(for mediaTitle: String, isPlaying: Bool) -> NowPlayingApplicationSnapshot? {
        guard isChromeRunning else { return nil }
        guard matchingChromeTab(for: mediaTitle) != nil else {
            AppLog.media.debug("browser source fallback found no matching Chrome tab")
            return nil
        }

        return NowPlayingApplicationSnapshot(
            displayName: chromeDisplayName,
            bundleIdentifier: chromeBundleIdentifier,
            isPlaying: isPlaying
        )
    }

    @discardableResult
    static func openMatchingChromeTab(for track: MediaTrack) -> Bool {
        guard track.sourceBundleIdentifier == chromeBundleIdentifier else { return false }
        guard let tab = matchingChromeTab(for: track.title) else { return false }

        let script = """
        tell application "\(chromeDisplayName)"
          if (count of windows) < \(tab.windowIndex) then return "false"
          set targetWindow to window \(tab.windowIndex)
          if (count of tabs of targetWindow) < \(tab.tabIndex) then return "false"
          set active tab index of targetWindow to \(tab.tabIndex)
          set index of targetWindow to 1
          activate
          return "true"
        end tell
        """

        return runAppleScript(script) == "true"
    }

    static func titleMatches(mediaTitle: String, tabTitle: String) -> Bool {
        let media = normalizedTitle(mediaTitle)
        let tab = normalizedTitle(tabTitle)
        guard media.count >= 4, tab.count >= 4 else { return false }

        return media == tab || tab.contains(media) || media.contains(tab)
    }

    private static var isChromeRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == chromeBundleIdentifier }
    }

    private static func matchingChromeTab(for mediaTitle: String) -> BrowserTab? {
        chromeTabs().first { tab in
            titleMatches(mediaTitle: mediaTitle, tabTitle: tab.title)
        }
    }

    private static func chromeTabs() -> [BrowserTab] {
        let script = """
        tell application "\(chromeDisplayName)"
          set output to ""
          set delimiter to ASCII character 9
          repeat with wi from 1 to count of windows
            set targetWindow to window wi
            repeat with ti from 1 to count of tabs of targetWindow
              set output to output & wi & delimiter & ti & delimiter & (title of tab ti of targetWindow as text) & linefeed
            end repeat
          end repeat
          return output
        end tell
        """

        guard let output = runAppleScript(script) else { return [] }
        return output
            .split(separator: "\n")
            .compactMap { row -> BrowserTab? in
                let parts = row.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
                guard
                    parts.count == 3,
                    let windowIndex = Int(parts[0]),
                    let tabIndex = Int(parts[1])
                else {
                    return nil
                }

                return BrowserTab(windowIndex: windowIndex, tabIndex: tabIndex, title: String(parts[2]))
            }
    }

    private static func normalizedTitle(_ value: String) -> String {
        let folded = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .lowercased()

        let excluded = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)

        let scalars = folded.unicodeScalars.filter { !excluded.contains($0) }
        return String(String.UnicodeScalarView(scalars))
    }

    private static func runAppleScript(_ source: String, timeout: TimeInterval = 0.9) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = source
            .split(separator: "\n", omittingEmptySubsequences: false)
            .flatMap { ["-e", String($0)] }

        let output = Pipe()
        let errorOutput = Pipe()
        process.standardOutput = output
        process.standardError = errorOutput

        do {
            try process.run()
        } catch {
            return nil
        }

        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }

        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
            AppLog.media.debug("browser source AppleScript timed out")
            return nil
        }

        guard process.terminationStatus == 0 else {
            let data = errorOutput.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            AppLog.media.debug(
                "browser source AppleScript failed status=\(process.terminationStatus, privacy: .public) error=\(message, privacy: .public)"
            )
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
