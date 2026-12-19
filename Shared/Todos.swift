//
//  Todos.swift
//  Ebb
//

import Foundation

nonisolated struct TodoItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    /// When it was checked off; nil while it's still to do.
    var completedAt: Date?
    /// Parked for later: kept in Ebb, left off the widget.
    var isSomeday = false

    var isDone: Bool { completedAt != nil }
}

nonisolated extension TodoItem {
    enum CodingKeys: String, CodingKey { case id, title, completedAt, isSomeday }

    /// To-dos saved by earlier versions had no Someday flag.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt)
        isSomeday = try c.decodeIfPresent(Bool.self, forKey: .isSomeday) ?? false
    }
}

nonisolated enum TodoStore {
    private static let key = "todos"

    /// The list as it should look at `date`: anything checked off before that day is gone.
    /// This never changes what's saved, because widgets draw their future entries ahead of
    /// time (like the one for after midnight) and that mustn't clear today's checked items.
    static func load(asOf date: Date = .now, calendar: Calendar = .current) -> [TodoItem] {
        clearingFinished(stored(), now: date, calendar: calendar)
    }

    /// Everything saved, including items finished on earlier days.
    private static func stored() -> [TodoItem] {
        guard let data = AppGroup.defaults.data(forKey: key),
              let items = try? JSONDecoder().decode([TodoItem].self, from: data) else { return [] }
        return items
    }

    /// Drops items checked off on an earlier day.
    static func clearingFinished(_ items: [TodoItem], now: Date, calendar: Calendar = .current) -> [TodoItem] {
        let today = calendar.startOfDay(for: now)
        return items.filter { item in
            guard let done = item.completedAt else { return true }
            return done >= today
        }
    }

    static func save(_ items: [TodoItem]) {
        if let data = try? JSONEncoder().encode(items) {
            AppGroup.defaults.set(data, forKey: key)
        }
    }

    static func toggle(id: UUID, now: Date = .now) {
        // Clearing old finished items here is safe: `now` is the real time of the tap.
        var items = load(asOf: now)
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].completedAt = items[index].isDone ? nil : now
        save(items)
    }

    /// Still to do first (in the order added), then today's finished ones.
    static func ordered(_ items: [TodoItem]) -> [TodoItem] {
        items.filter { !$0.isDone } + items.filter(\.isDone)
    }

    /// What a widget with room for `limit` rows shows. Checked items stay crossed out where
    /// they are, for the satisfaction of seeing them, as long as everything fits; when it
    /// doesn't, unfinished items get the room first.
    static func shown(_ items: [TodoItem], limit: Int) -> [TodoItem] {
        if items.count <= limit { return items }
        return Array(ordered(items).prefix(limit))
    }
}
