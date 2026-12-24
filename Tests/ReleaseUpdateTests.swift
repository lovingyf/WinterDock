import Foundation

extension Checks {
    @MainActor static func releaseUpdates() {
        let suite = "WinterDock.tests.updates.\(UUID().uuidString)"
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        func release(_ tag: String) -> URL {
            AppIdentity.repository.appendingPathComponent("releases/tag/\(tag)")
        }

        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let app = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        precondition(!app.unread && app.available == nil && app.reserveCheck(at: now))
        precondition(!app.reserveCheck(at: now))
        let invalid: [URL?] = [
            nil, AppIdentity.latestRelease, URL(string: "https://github.com/login"),
            URL(string: "https://github.com/other/WinterDock/releases/tag/v2.0.0"),
            URL(string: "https://example.org/lovingyf/WinterDock/releases/tag/v2.0.0"),
            URL(string: "https://github.com/lovingyf/WinterDock/releases/tag/v2.0.0?test"),
            release("v0.9.9"), release("v0.9.8"), release("v0.10.0-rc1"),
            release("v0.10"), release("v00.10.0"), release("v0.x.0")
        ]
        for bad in invalid {
            app.receive(bad, status: 200)
            precondition(!app.unread && app.available == nil)
        }
        let next = release("v0.10.0")
        app.receive(next, status: 403)
        app.receive(next, status: 404)
        precondition(!app.unread)
        app.receive(next, status: 200)
        precondition(app.unread && app.available == "0.10.0")
        let reopened = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        precondition(reopened.unread && !reopened.reserveCheck(at: now.addingTimeInterval(86399)))
        reopened.markRead()
        precondition(!reopened.unread && reopened.available == "0.10.0")

        let restarted = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        precondition(!restarted.unread && restarted.reserveCheck(at: now.addingTimeInterval(86400)))
        restarted.receive(next, status: 200)
        precondition(!restarted.unread && restarted.available == "0.10.0")
        restarted.receive(release("v0.10.1"), status: 200)
        precondition(restarted.unread)
        restarted.receive(nil, status: 503)
        precondition(restarted.unread)
        restarted.automatic = false
        let disabled = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        precondition(!disabled.unread && !disabled.reserveCheck(at: now.addingTimeInterval(172800)))
        disabled.automatic = true
        precondition(disabled.unread)
        disabled.markRead()
        disabled.receive(next, status: 200)
        precondition(!disabled.unread)
        let upgraded = ReleaseUpdates(installed: "0.10.0", defaults: prefs)
        precondition(!upgraded.unread && upgraded.available == nil)
        print("PASS: stable release checks, numeric ordering, throttling, opt-out and read state across launches")
    }
}
