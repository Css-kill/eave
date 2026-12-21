import Foundation
import NotchCommandCenterCore

protocol AudioLevelProviding: AnyObject {
    var diagnosticItem: DiagnosticItem { get }
    func snapshot(mediaTrack: MediaTrack) -> AudioLevelSnapshot
}

final class AudioLevelProvider: AudioLevelProviding {
    var diagnosticItem: DiagnosticItem {
        DiagnosticItem(
            name: ProductText.text(.diagnosticAudioVisualizer),
            status: .ok,
            detail: ProductText.text(.diagnosticAudioSynthetic)
        )
    }

    func snapshot(mediaTrack: MediaTrack) -> AudioLevelSnapshot {
        AudioLevelSynthesizer.snapshot(for: mediaTrack)
    }
}
