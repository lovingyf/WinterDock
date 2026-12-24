import Foundation
import Combine

// Snapshot the launched bundle at startup; an in-place rebuild must not make an
// already-running process claim the newer on-disk version.
struct AppIdentity {
    static let current=AppIdentity(bundle:.main)
    static let repository = URL(string: "https://github.com/lovingyf/WinterDock")!
    static let latestRelease = repository.appendingPathComponent("releases/latest")
    static let builds = repository.appendingPathComponent("actions/workflows/dmg.yml")
    let version:String
    let author:String
    init(bundle:Bundle) {
        let info=bundle.infoDictionary ?? [:]
        version=info["CFBundleShortVersionString"] as? String ?? "未知"
        author=info["WinterDockAuthor"] as? String ?? "未填写"
    }
    var summary:String {"冬日小镇 WinterDock \(version)\n作者：\(author)"}
}

// Only GitHub's public, stable vX.Y.Z releases can light the About badge.
final class ReleaseUpdates: ObservableObject {
    private enum Key {
        static let latest = "WinterDock.updates.latest"
        static let seen = "WinterDock.updates.seen"
        static let checked = "WinterDock.updates.checked"
        static let disabled = "WinterDock.updates.disabled"
    }
    private struct Release: Decodable {
        let tag_name: String
        let draft, prerelease: Bool
    }
    private let installed: String
    private let defaults: UserDefaults?
    @Published private var latest: String?
    @Published private var seen: String?
    @Published var automatic: Bool {
        didSet { defaults?.set(!automatic, forKey: Key.disabled) }
    }

    // No defaults in native tests and previews. They never contact GitHub.
    init(installed: String, defaults: UserDefaults?) {
        self.installed = installed
        self.defaults = defaults
        latest = defaults?.string(forKey: Key.latest)
        seen = defaults?.string(forKey: Key.seen)
        automatic = !(defaults?.bool(forKey: Key.disabled) ?? false)
    }

    private static func components(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == 3, numbers.allSatisfy({ $0 >= 0 }),
              numbers.map(String.init).joined(separator: ".") == version else { return nil }
        return numbers
    }

    var available: String? {
        guard automatic, let latest, let current = Self.components(installed),
              let next = Self.components(latest), current.lexicographicallyPrecedes(next) else { return nil }
        return latest
    }

    var unread: Bool {
        guard let available, let next = Self.components(available) else { return false }
        guard let seen, let read = Self.components(seen) else { return true }
        return read.lexicographicallyPrecedes(next)
    }

    func markRead() {
        guard unread, let available else { return }
        seen = available
        defaults?.set(available, forKey: Key.seen)
    }

    func receive(_ data: Data, status: Int) {
        guard automatic, status == 200, let release = try? JSONDecoder().decode(Release.self, from: data),
              !release.draft, !release.prerelease, release.tag_name.hasPrefix("v") else { return }
        let version = String(release.tag_name.dropFirst())
        guard Self.components(version) != nil else { return }
        latest = version
        defaults?.set(version, forKey: Key.latest)
    }

    func reserveCheck(at now: Date) -> Bool {
        guard automatic, let defaults else { return false }
        if let last = defaults.object(forKey: Key.checked) as? Date,
           (0..<86400).contains(now.timeIntervalSince(last)) { return false }
        // Reserve before starting I/O so rapid panel opens cannot send duplicate requests.
        defaults.set(now, forKey: Key.checked)
        return true
    }

    func checkIfDue() {
        guard reserveCheck(at: Date()) else { return }
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 12
        let session = URLSession(configuration: config)
        Task { @MainActor in
            defer { session.finishTasksAndInvalidate() }
            let path = AppIdentity.repository.path
            guard let url = URL(string: "https://api.github.com/repos\(path)/releases/latest") else { return }
            var request = URLRequest(url: url)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("WinterDock", forHTTPHeaderField: "User-Agent")
            guard let (data, response) = try? await session.data(for: request),
                  let http = response as? HTTPURLResponse else { return }
            receive(data, status: http.statusCode)
        }
    }
}
