import Foundation

enum ChristmasCountdown: Equatable {
    case remaining(days: Int, hours: Int, minutes: Int)
    case christmas

    init?(at date: Date, timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.dateComponents([.month, .day], from: date)
        if today.month == 12 && today.day == 25 {
            self = .christmas
            return
        }

        // Count from the start of this minute so the final minute never reads 00:00.
        let christmas = DateComponents(month: 12, day: 25, hour: 0, minute: 0)
        guard let start = calendar.dateInterval(of: .minute, for: date)?.start,
              let target = calendar.nextDate(after: start, matching: christmas, matchingPolicy: .nextTime)
        else { return nil }
        let left = calendar.dateComponents([.day, .hour, .minute], from: start, to: target)
        guard let days = left.day, let hours = left.hour, let minutes = left.minute else { return nil }
        self = .remaining(days: days, hours: hours, minutes: minutes)
    }
}
