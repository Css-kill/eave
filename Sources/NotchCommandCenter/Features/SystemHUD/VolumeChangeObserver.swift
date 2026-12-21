import AudioToolbox
import CoreAudio
import Foundation
import NotchCommandCenterCore

final class VolumeChangeObserver: @unchecked Sendable {
    private let updateVolume: @MainActor (SystemVolumeSnapshot) -> Void
    private let post: @MainActor (TransientEvent) -> Void
    private let queue = DispatchQueue(label: "notch-command-center.volume-observer", qos: .utility)
    private var defaultDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var defaultDeviceBlock: AudioObjectPropertyListenerBlock?
    private var volumeBlock: AudioObjectPropertyListenerBlock?
    private var muteBlock: AudioObjectPropertyListenerBlock?
    private var installedVolumeAddresses = [AudioObjectPropertyAddress]()
    private var lastSnapshot: Snapshot?
    private(set) var diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .ok, detail: ProductText.text(.diagnosticStarting))

    init(
        updateVolume: @escaping @MainActor (SystemVolumeSnapshot) -> Void,
        post: @escaping @MainActor (TransientEvent) -> Void
    ) {
        self.updateVolume = updateVolume
        self.post = post
    }

    func start() {
        guard defaultDeviceBlock == nil else {
            publish(lastSnapshot)
            return
        }
        guard let deviceID = readDefaultOutputDevice() else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .warning, detail: ProductText.text(.diagnosticNoOutputDevice))
            publish(nil)
            return
        }

        defaultDeviceID = deviceID
        lastSnapshot = readSnapshot(deviceID: deviceID)
        publish(lastSnapshot)
        installDefaultDeviceListener()
        installDeviceListeners(deviceID: deviceID)
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .ok, detail: ProductText.text(.diagnosticWorking))
    }

    func stop() {
        removeDeviceListeners()
        removeDefaultDeviceListener()
        defaultDeviceID = AudioObjectID(kAudioObjectUnknown)
        lastSnapshot = nil
        publish(nil)
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .ok, detail: ProductText.text(.diagnosticTurnedOff))
    }

    func setVolume(_ level: Double) {
        let targetLevel = VolumeLevelPlanner.clamp(level)
        queue.async { [weak self] in
            guard let self else { return }
            guard let deviceID = self.readDefaultOutputDevice() else {
                self.diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .warning, detail: ProductText.text(.diagnosticNoOutputDevice))
                self.publish(nil)
                return
            }

            self.defaultDeviceID = deviceID
            if targetLevel > 0 {
                _ = self.writeMute(false, deviceID: deviceID)
            }

            guard self.writeVolume(targetLevel, deviceID: deviceID) else {
                self.diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .warning, detail: ProductText.text(.diagnosticVolumeReadOnly))
                return
            }

            let snapshot = self.readSnapshot(deviceID: deviceID) ?? Snapshot(volume: targetLevel, muted: false)
            self.lastSnapshot = snapshot
            self.publish(snapshot)
            self.diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .ok, detail: ProductText.text(.diagnosticWorking))
        }
    }

    private func installDefaultDeviceListener() {
        var address = defaultDeviceAddress
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.handleDefaultDeviceChanged()
        }
        defaultDeviceBlock = block
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue, block)
    }

    private func removeDefaultDeviceListener() {
        guard let block = defaultDeviceBlock else { return }
        var address = defaultDeviceAddress
        AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue, block)
        defaultDeviceBlock = nil
    }

    private func installDeviceListeners(deviceID: AudioObjectID) {
        var muteAddress = muteAddress
        let volumeBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.emitIfChanged()
        }
        let muteBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.emitIfChanged()
        }

        self.volumeBlock = volumeBlock
        self.muteBlock = muteBlock
        installedVolumeAddresses = candidateVolumeAddresses
        var installedCount = 0
        for address in installedVolumeAddresses {
            var address = address
            if AudioObjectAddPropertyListenerBlock(deviceID, &address, queue, volumeBlock) == noErr {
                installedCount += 1
            }
        }
        AppLog.hud.info("Volume HUD installed volume listeners count=\(installedCount, privacy: .public)")
        AudioObjectAddPropertyListenerBlock(deviceID, &muteAddress, queue, muteBlock)
    }

    private func removeDeviceListeners() {
        guard defaultDeviceID != AudioObjectID(kAudioObjectUnknown) else { return }
        if let volumeBlock {
            for address in installedVolumeAddresses {
                var address = address
                AudioObjectRemovePropertyListenerBlock(defaultDeviceID, &address, queue, volumeBlock)
            }
        }
        if let muteBlock {
            var address = muteAddress
            AudioObjectRemovePropertyListenerBlock(defaultDeviceID, &address, queue, muteBlock)
        }
        volumeBlock = nil
        muteBlock = nil
        installedVolumeAddresses = []
    }

    private func handleDefaultDeviceChanged() {
        removeDeviceListeners()
        guard let deviceID = readDefaultOutputDevice() else {
            diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .warning, detail: ProductText.text(.diagnosticNoOutputDevice))
            lastSnapshot = nil
            publish(nil)
            return
        }
        defaultDeviceID = deviceID
        lastSnapshot = readSnapshot(deviceID: deviceID)
        publish(lastSnapshot)
        installDeviceListeners(deviceID: deviceID)
        diagnosticItem = DiagnosticItem(name: ProductText.text(.diagnosticVolumeHUD), status: .ok, detail: ProductText.text(.diagnosticWorking))
    }

    private func emitIfChanged() {
        guard let snapshot = readSnapshot(deviceID: defaultDeviceID) else { return }
        defer { lastSnapshot = snapshot }
        guard snapshot != lastSnapshot else { return }

        AppLog.hud.info("Volume HUD snapshot changed level=\(snapshot.volume, privacy: .public) muted=\(snapshot.muted, privacy: .public)")
        let volumeSnapshot = snapshot.systemVolumeSnapshot
        let updateVolume = updateVolume
        let postEvent = post
        Task { @MainActor in
            updateVolume(volumeSnapshot)
            postEvent(.volume(level: snapshot.volume, muted: snapshot.muted))
        }
    }

    private func publish(_ snapshot: Snapshot?) {
        let updateVolume = updateVolume
        let systemSnapshot = snapshot?.systemVolumeSnapshot ?? .unavailable
        Task { @MainActor in
            updateVolume(systemSnapshot)
        }
    }

    private func readDefaultOutputDevice() -> AudioObjectID? {
        var address = defaultDeviceAddress
        var deviceID = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr, deviceID != AudioObjectID(kAudioObjectUnknown) else { return nil }
        return deviceID
    }

    private func readSnapshot(deviceID: AudioObjectID) -> Snapshot? {
        guard let volume = readVolume(deviceID: deviceID) else { return nil }
        return Snapshot(volume: volume, muted: readMute(deviceID: deviceID) ?? false)
    }

    private func readVolume(deviceID: AudioObjectID) -> Double? {
        if let volume = readHALVolume(deviceID: deviceID, address: volumeAddress(element: kAudioObjectPropertyElementMain)) {
            return volume
        }

        let channelVolumes = [AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)]
            .compactMap { readHALVolume(deviceID: deviceID, address: volumeAddress(element: $0)) }
        if !channelVolumes.isEmpty {
            return channelVolumes.reduce(0, +) / Double(channelVolumes.count)
        }

        return readVirtualMainVolume(deviceID: deviceID)
    }

    private func readHALVolume(deviceID: AudioObjectID, address: AudioObjectPropertyAddress) -> Double? {
        var address = address
        var scalar = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &scalar)
        guard status == noErr else { return nil }
        return Double(scalar)
    }

    private func readVirtualMainVolume(deviceID: AudioObjectID) -> Double? {
        var address = virtualMainVolumeAddress
        var scalar = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &scalar)
        guard status == noErr else { return nil }
        return Double(scalar)
    }

    private func readMute(deviceID: AudioObjectID) -> Bool? {
        var address = muteAddress
        var muted = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted)
        guard status == noErr else { return nil }
        return muted != 0
    }

    private func writeVolume(_ level: Double, deviceID: AudioObjectID) -> Bool {
        let scalar = Float32(VolumeLevelPlanner.clamp(level))
        var wroteVolume = writeVolumeScalar(scalar, deviceID: deviceID, address: virtualMainVolumeAddress)

        for address in [
            volumeAddress(element: kAudioObjectPropertyElementMain),
            volumeAddress(element: 1),
            volumeAddress(element: 2)
        ] {
            wroteVolume = writeVolumeScalar(scalar, deviceID: deviceID, address: address) || wroteVolume
        }

        return wroteVolume
    }

    private func writeVolumeScalar(
        _ scalar: Float32,
        deviceID: AudioObjectID,
        address: AudioObjectPropertyAddress
    ) -> Bool {
        var address = address
        var value = scalar
        let size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value) == noErr
    }

    private func writeMute(_ muted: Bool, deviceID: AudioObjectID) -> Bool {
        var address = muteAddress
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value) == noErr
    }

    private var defaultDeviceAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private var candidateVolumeAddresses: [AudioObjectPropertyAddress] {
        [
            volumeAddress(element: kAudioObjectPropertyElementMain),
            volumeAddress(element: 1),
            volumeAddress(element: 2),
            virtualMainVolumeAddress
        ]
    }

    private func volumeAddress(element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: element
        )
    }

    private var virtualMainVolumeAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private var muteAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private struct Snapshot: Equatable, Sendable {
        var volume: Double
        var muted: Bool

        var systemVolumeSnapshot: SystemVolumeSnapshot {
            SystemVolumeSnapshot(level: volume, muted: muted)
        }
    }
}
