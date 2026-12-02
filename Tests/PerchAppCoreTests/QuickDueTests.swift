import Foundation
import PerchAppCore
import PerchCore
import Testing

/// The Todo rows' right-click Due Date ▸ quick picks and the Date & Time… popup's state, on their own.
@Suite struct QuickDueTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        calendar.firstWeekday = 2  // Monday first: the weekdays mustn't depend on it
        return calendar
    }

    func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    /// 2026-11-30 is a Monday … 2026-12-06 a Sunday.
    @Test func eachPickIsTheDayItSays() {
        let expected: [(now: Int, weekend: Int, nextWeek: Int)] = [
            (now: 30, weekend: 5, nextWeek: 7),  // Monday (Nov 30): Saturday, the Monday after
            (now: 2, weekend: 5, nextWeek: 7),   // Wednesday
            (now: 4, weekend: 5, nextWeek: 7),   // Friday
            (now: 5, weekend: 5, nextWeek: 7),   // Saturday: this one
            (now: 6, weekend: 6, nextWeek: 7),   // Sunday: still the weekend, Monday tomorrow
        ]
        for case let (now, weekend, nextWeek) in expected {
            let at = now == 30
                ? calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 15))!
                : date(now, 15)
            #expect(QuickDue.today.day(now: at, calendar: calendar) == calendar.startOfDay(for: at))
            #expect(QuickDue.tomorrow.day(now: at, calendar: calendar) == calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: at)))
            #expect(QuickDue.weekend.day(now: at, calendar: calendar) == date(weekend))
            #expect(QuickDue.nextWeek.day(now: at, calendar: calendar) == date(nextWeek))
        }
    }

    @Test func aTimeOfDayStaysAndAWholeDayStaysWhole() {
        let now = date(2, 10)
        let wholeDay = Item(title: "Renew the domain", dueAt: date(1), dueDateOnly: true)
        let none = Item(title: "Call Lin")
        let timed = Item(title: "Standup", dueAt: date(1, 15, 30))
        for item in [wholeDay, none] {
            let due = QuickDue.tomorrow.due(for: item, now: now, calendar: calendar)
            #expect(due.at == date(3) && due.dateOnly)
        }
        let due = QuickDue.nextWeek.due(for: timed, now: now, calendar: calendar)
        #expect(due.at == date(7, 15, 30) && !due.dateOnly)
    }

    @Test func dateAndTimeOpensOnTheCalendar() {
        let now = date(2, 10)
        let none = TodoEditor.due(Item(id: "t7k2", title: "Call Lin"), now: now, calendar: calendar)
        #expect(none.mode == .due(id: "t7k2") && !none.isLarge && none.fromPanel)
        #expect(none.calendarShown && none.hasDate && !none.hasTime && none.date == date(2))
        #expect(none.due(calendar: calendar)! == (date(2), true))

        let timed = TodoEditor.due(Item(id: "t7k2", title: "Call Lin", dueAt: date(4, 15)), now: now, calendar: calendar)
        #expect(timed.calendarShown && timed.hasTime && timed.date == date(4, 15))
    }
}
