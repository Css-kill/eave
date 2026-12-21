import AppKit
import Darwin
import Foundation
import NotchCommandCenterCore

enum UpdateDownloadStatus: Equatable {
    case idle
    case downloading(Double)
    case finished(URL)
    case failed(String)

    var displayName: String {
        switch self {
        case .idle:
            return ProductText.text(.downloadIdle)
        case .downloading(let progress):
            return "\(Int((progress * 100).rounded()))%"
        case .finished(let url):
            return ProductText.text(.downloadSaved, url.lastPathComponent)
        case .failed(let message):
            return message
        }
    }
}

final class UpdateDownloadService: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private var progress: (@Sendable (Double) -> Void)?
    private var completion: (@Sendable (Result<URL, Error>) -> Void)?
    private var session: URLSession?
    private var targetURL: URL?
    private var manifest: ReleaseManifest?

    func download(
        manifest: ReleaseManifest,
        progress: @escaping @Sendable (Double) -> Void,
        completion: @escaping @Sendable (Result<URL, Error>) -> Void
    ) {
        self.progress = progress
        self.completion = completion
        self.manifest = manifest
        self.targetURL = downloadsURL(for: manifest)

        let configuration = URLSessionConfiguration.default
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        self.session = session
        session.downloadTask(with: manifest.downloadURL).resume()
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        progress?(min(1, max(0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))))
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let targetURL, let manifest else {
            completion?(.failure(NSError(domain: "NotchCommandCenter", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing download target"])))
            return
        }

        do {
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: targetURL.path) {
                try fileManager.removeItem(at: targetURL)
            }
            try fileManager.moveItem(at: location, to: targetURL)
            try UpdateSecurityPolicy.verifyDownloadedFile(targetURL, manifest: manifest)
            applyQuarantineAttribute(to: targetURL, sourceURL: downloadTask.originalRequest?.url ?? manifest.downloadURL)
            completion?(.success(targetURL))
        } catch {
            try? FileManager.default.removeItem(at: targetURL)
            completion?(.failure(error))
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        if let error {
            completion?(.failure(error))
        }
        // The session retains its delegate (self); invalidation breaks the cycle.
        session.finishTasksAndInvalidate()
        self.session = nil
        self.manifest = nil
    }

    private func downloadsURL(for manifest: ReleaseManifest) -> URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads", isDirectory: true)
        return manifest.downloadDestination(in: downloads)
    }

    private func applyQuarantineAttribute(to fileURL: URL, sourceURL: URL) {
        let timestamp = String(Int(Date().timeIntervalSince1970), radix: 16)
        let value = "0081;\(timestamp);Eave;\(sourceURL.absoluteString)"
        _ = value.withCString { pointer in
            setxattr(fileURL.path, "com.apple.quarantine", pointer, strlen(pointer), 0, 0)
        }
    }
}
