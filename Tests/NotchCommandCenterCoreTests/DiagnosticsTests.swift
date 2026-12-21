import Testing
@testable import NotchCommandCenterCore

@Suite("Diagnostics")
struct DiagnosticsTests {
    @Test("overall status reports warning when any integration is degraded")
    func overallStatusReportsWarningWhenAnyIntegrationIsDegraded() {
        let diagnostics = DiagnosticsReport(items: [
            DiagnosticItem(name: "Window", status: .ok, detail: "Panel active"),
            DiagnosticItem(name: "Calendar", status: .warning, detail: "Permission missing")
        ])

        #expect(diagnostics.overallStatus == .warning)
    }

    @Test("overall status reports failure before warning")
    func overallStatusReportsFailureBeforeWarning() {
        let diagnostics = DiagnosticsReport(items: [
            DiagnosticItem(name: "Bluetooth", status: .warning, detail: "Unavailable"),
            DiagnosticItem(name: "Package", status: .failed, detail: "Missing DMG")
        ])

        #expect(diagnostics.overallStatus == .failed)
    }

    @Test("finds diagnostic items by name")
    func findsDiagnosticItemsByName() {
        let diagnostics = DiagnosticsReport(items: [
            DiagnosticItem(name: "Calendar", status: .warning, detail: "Permission missing"),
            DiagnosticItem(name: "Bluetooth", status: .ok, detail: "2 connected devices")
        ])

        #expect(diagnostics.item(named: "calendar")?.detail == "Permission missing")
        #expect(diagnostics.item(named: "Bluetooth")?.status == .ok)
        #expect(diagnostics.item(named: "Media") == nil)
    }
}
