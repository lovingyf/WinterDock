import Foundation

extension Checks {
    static func christmasCountdown() {
        let iso = ISO8601DateFormatter()
        let shanghai = TimeZone(identifier: "Asia/Shanghai")!
        let pacific = TimeZone(identifier: "America/Los_Angeles")!

        func check(_ timestamp: String, _ expected: ChristmasCountdown, in zone: TimeZone = shanghai) {
            let value = ChristmasCountdown(at: iso.date(from: timestamp)!, timeZone: zone)
            precondition(value == expected, "\(timestamp) in \(zone) gave \(String(describing: value))")
        }

        check("2026-12-22T11:07:00+08:00", .remaining(days: 2, hours: 12, minutes: 53))
        check("2026-12-22T11:07:59+08:00", .remaining(days: 2, hours: 12, minutes: 53))
        check("2026-12-22T11:08:00+08:00", .remaining(days: 2, hours: 12, minutes: 52))
        check("2026-12-24T23:59:59+08:00", .remaining(days: 0, hours: 0, minutes: 1))
        check("2026-12-24T16:00:00Z", .christmas)
        check("2026-12-24T16:00:00Z", .remaining(days: 0, hours: 16, minutes: 0), in: pacific)
        check("2026-12-25T23:59:59+08:00", .christmas)
        check("2026-12-26T00:00:00+08:00", .remaining(days: 364, hours: 0, minutes: 0))
        check("2027-12-26T00:00:00+08:00", .remaining(days: 365, hours: 0, minutes: 0))
        check("2026-07-04T00:00:00-07:00", .remaining(days: 174, hours: 0, minutes: 0), in: pacific)
        print("PASS: Christmas minute boundaries, local midnight, full holiday, next Christmas, leap year and DST")
    }
}
