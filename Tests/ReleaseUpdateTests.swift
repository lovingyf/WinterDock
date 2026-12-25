import Foundation

extension Checks {
    @MainActor static func releaseUpdates() {
        let suite = "WinterDock.tests.updates.\(UUID().uuidString)"
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        func release(_ tag: String) -> URL {
            AppIdentity.repository.appendingPathComponent("releases/tag/\(tag)")
        }

        func delay(_ model: ReleaseUpdates, _ seconds: TimeInterval) {
            guard let deadline = model.deadline else { preconditionFailure("no timer") }
            precondition(abs(deadline.timeIntervalSinceNow - seconds) < 2)
        }
        let app = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        app.start()
        defer { app.stop() }
        delay(app, 30)
        let initial = app.deadline!
        app.wake()
        precondition(abs(app.deadline!.timeIntervalSince(initial)) < 1)
        precondition(!app.unread && app.available == nil)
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
        precondition(AppIdentity.installer(for: app.available!).absoluteString ==
            "https://github.com/lovingyf/WinterDock/releases/download/v0.10.0/WinterDock-0.10.0.dmg")
        let reopened = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        delay(app, 86400)
        precondition(reopened.unread)
        reopened.markRead()
        precondition(!reopened.unread && reopened.available == "0.10.0")

        let restarted = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        restarted.start()
        delay(restarted, 30)
        precondition(!restarted.unread)
        restarted.receive(next, status: 200)
        precondition(!restarted.unread && restarted.available == "0.10.0")
        restarted.receive(release("v0.10.1"), status: 200)
        precondition(restarted.unread)
        restarted.receive(nil, status: 503)
        precondition(restarted.unread)
        delay(restarted, 3600)
        restarted.automatic = false
        precondition(restarted.deadline == nil)
        let disabled = ReleaseUpdates(installed: "0.9.9", defaults: prefs)
        disabled.start()
        defer { disabled.stop() }
        precondition(!disabled.unread && disabled.deadline == nil)
        disabled.automatic = true
        delay(disabled, 30)
        precondition(disabled.unread)
        disabled.markRead()
        disabled.receive(next, status: 200)
        precondition(!disabled.unread)
        let upgraded = ReleaseUpdates(installed: "0.10.0", defaults: prefs)
        precondition(!upgraded.unread && upgraded.available == nil)
        var calls = 0
        let manual = ReleaseUpdates(installed:"0.9.9", defaults:nil) {
            calls += 1
            switch calls {
            case 1: return (nil, 0)
            case 2: return (release("v0.9.9"), 200)
            default: return (next, 200)
            }
        }
        func complete() {
            let limit = Date().addingTimeInterval(3)
            while manual.state == .checking && Date() < limit {
                RunLoop.main.run(until:Date().addingTimeInterval(0.01))
            }
            precondition(manual.state != .checking)
        }
        manual.automatic=false
        manual.start()
        precondition(manual.deadline == nil)
        manual.checkManually()
        manual.checkManually()
        precondition(manual.state == .checking)
        complete()
        precondition(calls == 1 && manual.state == .failed && manual.deadline == nil)
        manual.checkManually()
        complete()
        precondition(manual.state == .current && manual.deadline == nil)
        manual.automatic=true
        manual.checkManually()
        complete()
        precondition(calls == 3 && manual.available == "0.10.0" && !manual.unread)
        delay(manual, 86400)
        manual.viewingAbout = { true }
        manual.receive(release("v0.10.1"), status:200)
        precondition(!manual.unread)
        manual.viewingAbout = { false }
        manual.receive(release("v0.10.2"), status:200)
        precondition(manual.unread)
        manual.stop()
        precondition(manual.deadline == nil)
        print("PASS: startup, daily and retry timers, manual opt-out, duplicate clicks, current version and read state")
    }
}
