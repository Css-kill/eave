import Foundation
import NotchCommandCenterCore

final class DiagnosticsExporter {
    func export(report: DiagnosticsReport, settings: AppSettings) -> URL? {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("NotchCommandCenter/Diagnostics", isDirectory: true)
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let fileURL = directory.appendingPathComponent("diagnostics-\(formatter.string(from: Date())).json")

        let payload: [String: Any] = [
            "generatedAt": ISO8601DateFormatter().string(from: Date()),
            "overallStatus": report.overallStatus.rawValue,
            "settings": [
                "enabledModules": settings.enabledModules.map(\.rawValue).sorted(),
                "displayPolicy": settings.displayPolicy.rawValue,
                "launchAtLogin": settings.launchAtLogin,
                "mediaProviderPreference": settings.mediaProviderPreference.rawValue,
                "clipboardMonitoringEnabled": settings.clipboardMonitoringEnabled,
                "protectSensitiveClipboardContent": settings.protectSensitiveClipboardContent,
                "updateFeedURL": settings.updateFeedURL ?? ""
            ],
            "items": report.items.map { item in
                [
                    "name": item.name,
                    "status": item.status.rawValue,
                    "detail": item.detail
                ]
            }
        ]

        guard
            JSONSerialization.isValidJSONObject(payload),
            let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        else {
            return nil
        }

        do {
            try data.write(to: fileURL, options: [.atomic])
            return fileURL
        } catch {
            return nil
        }
    }
}
