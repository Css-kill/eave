import Foundation
import IOBluetooth
import NotchCommandCenterCore

final class BluetoothDeviceObserver: NSObject, @unchecked Sendable {
    private let post: @MainActor (TransientEvent) -> Void
    private var connectNotification: IOBluetoothUserNotification?
    private var disconnectNotifications: [IOBluetoothUserNotification] = []
    private(set) var diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBluetoothHUD), status: .ok, detail: ProductText.text(.diagnosticStarting))

    init(post: @escaping @MainActor (TransientEvent) -> Void) {
        self.post = post
        super.init()
    }

    func start() {
        guard connectNotification == nil else { return }
        connectNotification = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(deviceConnected(_:device:))
        )
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBluetoothHUD), status: .ok, detail: ProductText.text(.diagnosticWorking))
    }

    func stop() {
        connectNotification?.unregister()
        connectNotification = nil
        disconnectNotifications.forEach { $0.unregister() }
        disconnectNotifications = []
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticBluetoothHUD), status: .ok, detail: ProductText.text(.diagnosticTurnedOff))
    }

    @objc private func deviceConnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        postDevice(device, connected: true)
        if let disconnect = device.register(forDisconnectNotification: self, selector: #selector(deviceDisconnected(_:device:))) {
            disconnectNotifications.append(disconnect)
        }
    }

    @objc private func deviceDisconnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        postDevice(device, connected: false)
        notification.unregister()
        disconnectNotifications.removeAll { $0 === notification }
    }

    private func postDevice(_ device: IOBluetoothDevice, connected: Bool) {
        let name = device.name ?? "Bluetooth Device"
        let postEvent = post
        Task { @MainActor in
            postEvent(.bluetoothDevice(name: name, connected: connected, batteryLevel: nil))
        }
    }
}
