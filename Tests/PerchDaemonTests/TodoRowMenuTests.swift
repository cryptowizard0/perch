import Foundation
import PerchAppCore
import PerchClient
import PerchCore
import Testing
@testable import PerchDaemon

/// A Todo row's right-click List ▸ and Due Date ▸: moving a todo to another checked list, the quick due dates, Date &
/// Time… and Remove Due Date. A real perchd, the notch app's model as the bridge (or a plain app through perchd), a fake
/// Reminders database.
@MainActor
@Suite struct TodoRowMenuTests {
    let lists = TodoListsTests()
    var support: RemindersBridgeTests { lists.support }

    func id(_ store: FakeRemindersStore, _ name: String) -> String? { store.list(name)?.id }

    @Test func listMovesTheTodoAndKeepsTheRest() async throws {
        let d = try TestDaemon()
        let (store, defaults) = lists.store(checked: ["Work", "Home"])
        let invoice = store.phoneAdd("send the invoice", priority: 1, notes: "net 30", flagged: true)
        let (model, _) = try await lists.bridge(d, store, defaults)
        defer { model.disconnect() }
        try await support.until { model.todos.openCount == 1 && model.todoLists.count == 3 }
        let item = try #require(model.todos.items.first)
        #expect(model.moveTargets(for: item).map(\.title) == ["Perch", "Work", "Home"])

        model.move(item, to: try #require(model.todoLists.first { $0.title == "Home" }))
        try await support.until { store.entry(invoice)?.list == id(store, "Home") }
        let entry = try #require(store.entry(invoice))
        #expect(entry.flagged && entry.reminder.priority == 1 && entry.reminder.notes == "net 30")
        try await support.until { model.todos.items.first?.listName == "Home" }
        #expect(model.todos.items.first?.id == item.id)
        #expect(model.flash == nil)
    }

    @Test func quickPicksKeepTheTimeAndItsAlarm() async throws {
        let calendar = Calendar.current
        let now = Date()
        let at = calendar.date(bySettingHour: 15, minute: 30, second: 0, of: calendar.startOfDay(for: now))!
        let d = try TestDaemon()
        let store = FakeRemindersStore()
        let id = store.phoneAdd("Standup", dueAt: at, alarms: [at])
        let model = try await support.bridge(d, store)
        defer { model.disconnect() }
        try await support.until { model.todos.openCount == 1 }
        let item = try #require(model.todos.items.first)
        #expect(item.dueAt == at && !item.dueDateOnly)

        // Next Week: the same time on that Monday, and the alarm goes with it.
        model.setDue(item, QuickDue.nextWeek.due(for: item, now: now))
        let monday = calendar.date(bySettingHour: 15, minute: 30, second: 0, of: QuickDue.nextWeek.day(now: now))!
        try await support.until { store.entry(id)?.reminder.dueAt == monday }
        #expect(store.entry(id)?.reminder.dueDateOnly == false && store.entry(id)?.alarms == [monday])

        // Remove Due Date: no date, no alarm.
        try await support.until { model.todos.items.first?.dueAt == monday }
        model.setDue(try #require(model.todos.items.first), nil)
        try await support.until { store.entry(id)?.reminder.dueAt == nil }
        #expect(store.entry(id)?.alarms == [])
    }

    @Test func dateAndTimeSavesOnlyTheDueDate() async throws {
        let d = try TestDaemon()
        let store = FakeRemindersStore()
        let id = store.phoneAdd("Call Lin", priority: 9, notes: "keep")
        let model = try await support.bridge(d, store)
        defer { model.disconnect() }
        try await support.until { model.todos.openCount == 1 }
        let item = try #require(model.todos.items.first)

        model.openDue(item)
        #expect(model.editor?.mode == .due(id: item.id) && model.editor?.calendarShown == true)
        model.editor?.setHasTime(true, now: Date())
        let due = try #require(model.editor?.date)
        #expect(model.submitEditor())
        #expect(model.editor == nil)
        try await support.until { store.entry(id)?.reminder.dueAt == Service.wholeSeconds(due) }
        let entry = try #require(store.entry(id))
        #expect(!entry.reminder.dueDateOnly && entry.reminder.title == "Call Lin" && entry.reminder.notes == "keep")
        #expect(entry.reminder.priority == 9)

        // Esc: nothing.
        try await support.until { model.todos.items.first?.dueAt != nil }
        let before = store.entries
        model.openDue(try #require(model.todos.items.first))
        model.editor?.clearDue(now: Date())
        model.closeEditor()
        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(store.entries == before)
    }

    /// A plain app (not the bridge) moves and dates through perchd, which hands it to the bridge.
    @Test func aPlainAppMovesAndDatesThroughPerchd() async throws {
        let d = try TestDaemon()
        let (store, defaults) = lists.store(checked: ["Work"])
        let invoice = store.phoneAdd("send the invoice")
        let (model, _) = try await lists.bridge(d, store, defaults)
        defer { model.disconnect() }
        let plain = QueueModel()
        plain.connect(client: d.client)
        defer { plain.disconnect() }
        try await support.until { plain.todos.openCount == 1 && plain.todoLists.count == 2 }
        let item = try #require(plain.todos.items.first)

        plain.move(item, to: try #require(plain.todoLists.first { $0.title == "Work" }))
        try await support.until { store.entry(invoice)?.list == id(store, "Work") }
        try await support.until { plain.todos.items.first?.listName == "Work" }
        let moved = try #require(plain.todos.items.first)
        plain.setDue(moved, QuickDue.tomorrow.due(for: moved, now: Date()))
        try await support.until { store.entry(invoice)?.reminder.dueAt == QuickDue.tomorrow.day(now: Date()) }
        #expect(store.entry(invoice)?.reminder.dueDateOnly == true && store.entry(invoice)?.list == id(store, "Work"))
    }
}
