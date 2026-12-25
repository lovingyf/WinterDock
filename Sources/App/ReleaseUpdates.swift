import Foundation
import Combine

// Snapshot the launched bundle at startup; an in-place rebuild must not make an
// already-running process claim the newer on-disk version.
struct AppIdentity {
    static let current=AppIdentity(bundle:.main)
    static let repository = URL(string: "https://github.com/lovingyf/WinterDock")!
    static let history = repository.appendingPathComponent("releases")
    static let latestRelease = repository.appendingPathComponent("releases/latest")
    static func installer(for version: String) -> URL {
        history.appendingPathComponent("download/v\(version)/WinterDock-\(version).dmg")
    }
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
        static let disabled = "WinterDock.updates.disabled"
    }
    private let installed: String
    private let defaults: UserDefaults?
    @Published private var latest: String?
    @Published private var seen: String?
    enum State { case idle, checking, current, failed }
    typealias Fetch = () async -> (URL?, Int)
    private let fetch: Fetch
    private var running = false
    private var userRequested = false
    private var timer: Timer?
    private var request: Task<Void, Never>?
    private(set) var deadline: Date?
    var viewingAbout: () -> Bool = { false }
    @Published private(set) var state: State = .idle
    @Published var automatic: Bool {
        didSet {
            guard automatic != oldValue else { return }
            defaults?.set(!automatic, forKey: Key.disabled)
            if automatic {
                schedule(after: 30)
            } else {
                cancelTimer()
                if request != nil && !userRequested {
                    request?.cancel()
                    request = nil
                    state = .idle
                }
            }
        }
    }

    init(installed: String, defaults: UserDefaults?, fetch: Fetch? = nil) {
        self.installed = installed
        self.defaults = defaults
        // Test models without a defaults domain never contact GitHub.
        self.fetch = fetch ?? (defaults == nil ? { (nil, 0) } : Self.fetchRelease)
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
        guard let latest, let current = Self.components(installed),
              let next = Self.components(latest), current.lexicographicallyPrecedes(next) else { return nil }
        return latest
    }

    var unread: Bool { automatic && newerThanSeen }

    private var newerThanSeen: Bool {
        guard let available, let next = Self.components(available) else { return false }
        guard let seen, let read = Self.components(seen) else { return true }
        return read.lexicographicallyPrecedes(next)
    }

    func markRead() {
        guard newerThanSeen, let available else { return }
        seen = available
        defaults?.set(available, forKey: Key.seen)
    }

    // Only accept the official repository's canonical release destination.
    static func version(at destination: URL?, status: Int) -> String? {
        let prefix = AppIdentity.repository.absoluteString + "/releases/tag/v"
        guard status == 200, let target = destination?.absoluteString,
              target.hasPrefix(prefix) else { return nil }
        let version = String(target.dropFirst(prefix.count))
        return components(version) == nil ? nil : version
    }

    func start() {
        running = true
        schedule(after: 30)
    }

    func stop() {
        running = false
        cancelTimer()
        request?.cancel()
        request = nil
        state = .idle
    }

    private func cancelTimer() {
        timer?.invalidate()
        timer = nil
        deadline = nil
    }

    private func schedule(after delay: TimeInterval) {
        cancelTimer()
        guard running, automatic, request == nil else { return }
        let due = Date().addingTimeInterval(delay)
        deadline = due
        let alarm = Timer(fire: due, interval: 0, repeats: false) { [weak self] _ in
            self?.check(manual: false)
        }
        timer = alarm
        RunLoop.main.add(alarm, forMode: .common)
    }

    func wake() {
        // Run-loop timers can pause during sleep. Keep the original wall-clock deadline.
        if let deadline { schedule(after: max(0, deadline.timeIntervalSinceNow)) }
    }

    func checkManually() { check(manual: true) }

    private func check(manual: Bool) {
        guard manual || (running && automatic) else { return }
        if request != nil {
            // A manual click can share an in-flight automatic check.
            if manual { userRequested = true }
            return
        }
        cancelTimer()
        userRequested = manual
        state = .checking
        let fetch = self.fetch
        request = Task { @MainActor [weak self] in
            let result = await fetch()
            guard !Task.isCancelled, let self else { return }
            self.request = nil
            let manual = self.userRequested
            self.userRequested = false
            self.receive(result.0, status: result.1, manual: manual)
        }
    }

    func receive(_ destination: URL?, status: Int, manual: Bool = false) {
        guard manual || automatic else { return }
        guard let version = Self.version(at: destination, status: status) else {
            state = manual ? .failed : .idle
            schedule(after: 3600)
            return
        }
        latest = version
        defaults?.set(version, forKey: Key.latest)
        if manual || viewingAbout() { markRead() }
        state = manual && available == nil ? .current : .idle
        schedule(after: 86400)
    }

    func resetFeedback() {
        if state != .checking { state = .idle }
    }

    private static func fetchRelease() async -> (URL?, Int) {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 12
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        var request = URLRequest(url: AppIdentity.latestRelease)
        request.httpMethod = "HEAD"
        request.setValue("WinterDock", forHTTPHeaderField: "User-Agent")
        guard let (_, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse else { return (nil, 0) }
        return (http.url, http.statusCode)
    }
}
