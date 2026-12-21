import AppKit
import Foundation
import NotchCommandCenterCore
import Observation

@MainActor
@Observable
final class UpdateFeature {
    private(set) var status: UpdateStatus = .notConfigured
    private(set) var downloadStatus: UpdateDownloadStatus = .idle

    private let downloadService = UpdateDownloadService()

    func check(feedURL feedURLString: String) {
        guard let url = URL(string: feedURLString) else {
            setStatus(.notConfigured)
            return
        }
        guard UpdateSecurityPolicy.acceptsFeedURL(url) else {
            setStatus(.failed(UpdateSecurityError.insecureFeedURL.localizedDescription))
            return
        }

        UpdateCheckService().check(feedURL: url) { [weak self] status in
            Task { @MainActor in
                self?.setStatus(status)
            }
        }
    }

    func downloadAvailable() {
        guard case .available(let manifest) = status else { return }
        setDownloadStatus(.downloading(0))
        downloadService.download(
            manifest: manifest,
            progress: { [weak self] progress in
                Task { @MainActor in
                    self?.setDownloadStatus(.downloading(progress))
                }
            },
            completion: { [weak self] result in
                Task { @MainActor in
                    switch result {
                    case .success(let url):
                        self?.setDownloadStatus(.finished(url))
                        let didOpen = NSWorkspace.shared.open(url)
                        UpdateInstallPromptPresenter.show(downloadURL: url, didOpen: didOpen)
                    case .failure(let error):
                        self?.setDownloadStatus(.failed(error.localizedDescription))
                    }
                }
            }
        )
    }

    private func setStatus(_ status: UpdateStatus) {
        guard self.status != status else { return }
        self.status = status
    }

    private func setDownloadStatus(_ status: UpdateDownloadStatus) {
        guard downloadStatus != status else { return }
        downloadStatus = status
    }
}
