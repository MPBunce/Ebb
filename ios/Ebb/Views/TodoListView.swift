//
//  TodoListView.swift
//  Ebb
//

import SwiftUI
import WidgetKit

struct TodoListView: View {
    @Environment(LauncherStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Router.self) private var router
    @FocusState private var isAdding: Bool

    @State private var items = TodoStore.load()
    @State private var newTitle = ""

    private var open: [TodoItem] { items.filter { !$0.isDone && !$0.isSomeday } }
    private var someday: [TodoItem] { items.filter { !$0.isDone && $0.isSomeday } }
    private var done: [TodoItem] { items.filter(\.isDone) }

    var body: some View {
        Group {
            if store.isPlus {
                list
            } else {
                RoutinesLocked(title: "To-Do",
                               detail: "A to-do list on your Home Screen that clears what you've finished every night.") {
                    VStack(spacing: 14) {
                        SampleRow(title: "Call the dentist", detail: "", done: false)
                        SampleRow(title: "Buy groceries", detail: "", done: true)
                        SampleRow(title: "Book flights", detail: "Someday", done: false)
                    }
                }
            }
        }
        .onAppear(perform: focusIfAsked)
        .onChange(of: router.focusNewTodo) { focusIfAsked() }
        .navigationTitle("To-Do")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: scenePhase) { _, phase in
            // Items may have been checked off on the widget, or cleared overnight.
            if phase == .active { items = TodoStore.load() }
        }
    }

    private var list: some View {
        List {
            Section {
                HStack {
                    TextField("Add a to-do", text: $newTitle)
                        .focused($isAdding)
                        .submitLabel(.done)
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            if !open.isEmpty {
                Section {
                    ForEach(open) { item in
                        row(item)
                    }
                    .onMove { from, to in
                        var reordered = open
                        reordered.move(fromOffsets: from, toOffset: to)
                        items = reordered + someday + done
                        save()
                    }
                } header: {
                    Text("Today")
                } footer: {
                    Text("The widget shows these, top first. Drag to reorder in Edit.")
                }
            }

            if !someday.isEmpty {
                Section {
                    ForEach(someday) { item in
                        row(item)
                    }
                    .onMove { from, to in
                        var reordered = someday
                        reordered.move(fromOffsets: from, toOffset: to)
                        items = open + reordered + done
                        save()
                    }
                } header: {
                    Text("Someday")
                } footer: {
                    Text("Kept here, off the widget. Swipe one to move it to Today.")
                }
            }

            if !done.isEmpty {
                Section {
                    ForEach(done) { item in
                        row(item)
                    }
                } header: {
                    Text("Done today")
                } footer: {
                    Text("Finished items clear at midnight.")
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            if open.count + someday.count > 1 { EditButton() }
        }
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("Nothing to do",
                                       systemImage: "checkmark.circle",
                                       description: Text("Add a to-do above."))
                    .allowsHitTesting(false)
                    .padding(.top, 120)
            }
        }
    }

    private func row(_ item: TodoItem) -> some View {
        Button {
            toggle(item)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isDone ? Color.indigo : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                Text(item.title)
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? .secondary : .primary)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button("Delete", role: .destructive) { delete(item) }
            if !item.isDone {
                Button(item.isSomeday ? "Today" : "Someday") { moveToSomeday(item, !item.isSomeday) }
                    .tint(.indigo)
            }
        }
        .accessibilityValue(item.isDone ? "Done" : item.isSomeday ? "Someday" : "To do")
    }

    /// The To-Do widget's + opens this page ready to type.
    private func focusIfAsked() {
        guard router.focusNewTodo else { return }
        router.focusNewTodo = false
        Task {
            // Wait for the page to finish appearing, or the keyboard won't show.
            try? await Task.sleep(for: .milliseconds(450))
            isAdding = true
        }
    }

    private func add() {
        let title = newTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        items = open + [TodoItem(title: title)] + someday + done
        newTitle = ""
        save()
    }

    private func toggle(_ item: TodoItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].completedAt = items[index].isDone ? nil : .now
        save()
    }

    private func delete(_ item: TodoItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    private func moveToSomeday(_ item: TodoItem, _ someday: Bool) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        withAnimation { items[index].isSomeday = someday }
        save()
    }

    private func save() {
        TodoStore.save(items)
        reloadRoutineWidgets()
    }
}
