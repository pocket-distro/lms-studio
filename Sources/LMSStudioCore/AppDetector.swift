import Foundation

/// Detects whether suite applications are installed in `/Applications` or `~/Applications`.
public struct AppDetector: Sendable {
    public let searchDirectories: [URL]

    public init(searchDirectories: [URL] = AppDetector.defaultDirectories) {
        self.searchDirectories = searchDirectories
    }

    public static var defaultDirectories: [URL] {
        [
            URL(filePath: "/Applications"),
            FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications"),
        ]
    }

    public func installedURL(for app: SuiteApp) -> URL? {
        let fm = FileManager.default
        for directory in searchDirectories {
            for bundleName in app.appBundleNames {
                let candidate = directory.appending(path: bundleName)
                if fm.fileExists(atPath: candidate.path(percentEncoded: false)) {
                    return candidate
                }
            }
        }
        return nil
    }
}
