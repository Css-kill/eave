import CoreGraphics
import Darwin
import Foundation
import NotchCommandCenterCore

final class BrightnessChangeObserver: @unchecked Sendable {
    private typealias DisplayServicesGetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32

    private let post: @MainActor (TransientEvent) -> Void
    private var getBrightness: DisplayServicesGetBrightness?
    private var handle: UnsafeMutableRawPointer?
    private var timer: Timer?
    private var lastLevel: Double?
    private(set) var diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBrightnessHUD), status: .ok, detail: ProductText.text(.diagnosticTurnedOff))

    init(post: @escaping @MainActor (TransientEvent) -> Void) {
        self.post = post
        loadDisplayServices()
    }

    func start() {
        guard timer == nil else { return }
        guard getBrightness != nil else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBrightnessHUD), status: .warning, detail: ProductText.text(.diagnosticBrightnessUnavailable))
            return
        }

        lastLevel = readBrightness()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.poll()
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBrightnessHUD), status: .ok, detail: ProductText.text(.diagnosticWorking))
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        lastLevel = nil
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBrightnessHUD), status: .ok, detail: ProductText.text(.diagnosticTurnedOff))
    }

    private func poll() {
        guard let level = readBrightness() else { return }
        defer { lastLevel = level }
        guard let lastLevel, abs(level - lastLevel) >= 0.005 else { return }
        let postEvent = post
        Task { @MainActor in
            postEvent(.brightness(level: level))
        }
    }

    private func readBrightness() -> Double? {
        guard let getBrightness else { return nil }
        var level = Float(0)
        let status = getBrightness(CGMainDisplayID(), &level)
        guard status == 0 else { return nil }
        return Double(level)
    }

    private func loadDisplayServices() {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        guard let handle = dlopen(path, RTLD_LAZY) else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBrightnessHUD), status: .warning, detail: ProductText.text(.diagnosticBrightnessUnavailable))
            return
        }
        self.handle = handle

        guard let symbol = dlsym(handle, "DisplayServicesGetBrightness") else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBrightnessHUD), status: .warning, detail: ProductText.text(.diagnosticBrightnessUnavailable))
            return
        }
        getBrightness = unsafeBitCast(symbol, to: DisplayServicesGetBrightness.self)
    }
}
