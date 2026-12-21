//
//  TodoWidget.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

struct ToggleTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Check Off To-Do"
    static let isDiscoverable = false

    @Parameter(title: "To-Do") var itemID: String

    init() {}
    init(id: UUID) { itemID = id.uuidString }

    func perform() async throws -> some IntentResult {
        if EbbPlus.isActive, let id = UUID(uuidString: itemID) {
            TodoStore.toggle(id: id)
        }
        return .result()
    }
}

struct TodoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyEntry

    private var limit: Int {
        switch family {
        case .systemSmall: 4
        case .systemMedium: 4
        default: 10
        }
    }

    var body: some View {
        Group {
            if !EbbPlus.isActive {
                PlusLocked(name: "To-Do")
            } else {
                // Someday items stay in Ebb.
                content(TodoStore.load(asOf: entry.date).filter { !$0.isSomeday })
            }
        }
        .padding(16)
        .ebbWidgetStyle(spot: entry.spot, identity: "todo")
        .widgetURL(DeepLink.home.url)
    }

    @ViewBuilder
    private func content(_ items: [TodoItem]) -> some View {
        let left = items.filter { !$0.isDone }.count
        let shown = TodoStore.shown(items, limit: limit)
        VStack(alignment: .leading, spacing: family == .systemLarge ? 11 : 7) {
            HStack(alignment: .center) {
                Text("To-Do").font(.caption).opacity(0.6)
                Spacer()
                // Widgets can't take typing, so + opens Ebb ready to add one.
                Link(destination: DeepLink.addTodo.url) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(.primary.opacity(0.1)))
                }
                .accessibilityLabel("Add a to-do")
            }
            if items.isEmpty {
                Spacer(minLength: 0)
                Text("Nothing to do")
                    .font(family == .systemLarge ? .title3 : .subheadline)
                    .opacity(0.6)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                ForEach(shown) { item in
                    Button(intent: ToggleTodoIntent(id: item.id)) {
                        HStack(spacing: 10) {
                            Check(isOn: item.isDone, size: family == .systemLarge ? 20 : 17)
                            Text(item.title)
                                .font(family == .systemLarge ? .body : .subheadline)
                                .strikethrough(item.isDone)
                                .opacity(item.isDone ? 0.45 : 1)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                // Only unfinished items count as "more"; hidden finished ones don't need a mention.
                let hiddenOpen = left - shown.filter { !$0.isDone }.count
                if hiddenOpen > 0 {
                    Text("+\(hiddenOpen) more")
                        .font(.caption)
                        .opacity(0.5)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct TodoWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "EbbTodo", intent: PositionIntent.self, provider: DailyProvider()) { entry in
            TodoWidgetView(entry: entry)
        }
        .configurationDisplayName("To-Do")
        .description("Check things off right on your Home Screen. Checked items clear at midnight. Ebb Plus.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
