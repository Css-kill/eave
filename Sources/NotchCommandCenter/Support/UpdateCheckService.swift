import Foundation
import NotchCommandCenterCore

enum UpdateStatus: Equatable {
    case notConfigured
    case checking
    case current
    /// The feed answered but has nothing published yet (HTTP 404).
    case unpublished
    case available(ReleaseManifest)
    case failed(String)

    var displayName: String {
        switch self {
        case .notConfigured:
            return ProductText.text(.updateNoFeed)
        case .checking:
            return ProductText.text(.updateChecking)
        case .current:
            return ProductText.text(.updateCurrent)
        case .unpublished:
            return ProductText.text(.updateUnpublished)
        case .available(let manifest):
            return ProductText.text(.updateAvailable, manifest.version)
        case .failed:
            return ProductText.text(.updateFailed)
        }
    }

    var detail: String {
        switch self {
        case .notConfigured:
            return ProductText.text(.updateNoFeedDetail)
        case .checking:
            return ProductText.text(.updateCheckingDetail)
        case .current:
            return ProductText.text(.updateCurrentDetail)
        case .unpublished:
            return ProductText.text(.updateUnpublishedDetail)
        case .available(let manifest):
            return manifest.downloadURL.absoluteString
        case .failed(let message):
            return message
        }
    }
}

final class UpdateCheckService {
    func check(feedURL: URL, completion: @escaping @Sendable (UpdateStatus) -> Void) {
        completion(.checking)
        URLSession.shared.dataTask(with: feedURL) { data, response, error in
            if let error {
                completion(.failed(error.localizedDescription))
                return
            }

            if let code = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(code) {
                completion(code == 404 ? .unpublished : .failed(ProductText.text(.updateFeedHTTPError, code)))
                return
            }

            guard let data else {
                completion(.failed("Release feed returned no data"))
                return
            }

            do {
                let manifest = try JSONDecoder().decode(ReleaseManifest.self, from: data)
                if let error = UpdateSecurityPolicy.validationError(for: manifest) {
                    completion(.failed(error.localizedDescription))
                    return
                }
                let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
                completion(manifest.isNewer(than: currentVersion) ? .available(manifest) : .current)
            } catch {
                completion(.failed(ProductText.text(.updateFeedUnreadable)))
            }
        }.resume()
    }
}
