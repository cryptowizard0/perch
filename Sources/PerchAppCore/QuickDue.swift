import Foundation
import PerchCore

/// The Todo rows' right-click Due Date ▸ quick picks, like Reminders' own: Today, Tomorrow, This Weekend, Next Week.
/// A todo with a time keeps its time of day on the new day (and its alarm follows, `ReminderChange.alarms`); one
/// without stays a whole day. Date & Time… and Remove Due Date are next to them in the menu, not here.
public enum QuickDue: CaseIterable, Sendable {
    case today
    case tomorrow
    /// The coming Saturday; today on a Saturday or a Sunday.
    case weekend
    /// The coming Monday, never today.
    case nextWeek

    public var label: String {
        switch self {
        case .today: return "Today"
        case .tomorrow: return "Tomorrow"
        case .weekend: return "This Weekend"
        case .nextWeek: return "Next Week"
        }
    }

    /// The day it means (midnight).
    public func day(now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        // Gregorian weekdays whatever the first day of the week: 1 Sunday … 7 Saturday.
        let weekday = calendar.component(.weekday, from: today)
        let days: Int
        switch self {
        case .today: days = 0
        case .tomorrow: days = 1
        case .weekend: days = weekday == 1 ? 0 : 7 - weekday
        case .nextWeek: days = (9 - weekday) % 7 == 0 ? 7 : (9 - weekday) % 7  // Monday is 2
        }
        return calendar.date(byAdding: .day, value: days, to: today)!
    }

    /// The due date it gives `item`: that day, at the item's time of day if it has one, else the whole day.
    public func due(for item: Item, now: Date, calendar: Calendar = .current) -> (at: Date, dateOnly: Bool) {
        let day = day(now: now, calendar: calendar)
        guard let at = item.dueAt, !item.dueDateOnly else { return (day, true) }
        let time = calendar.dateComponents([.hour, .minute, .second], from: at)
        let timed = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: time.second ?? 0, of: day)
        return (timed ?? day, timed == nil)
    }
}
