//
//  RoutinesView.swift
//  Ebb
//
//  Ebb Plus habits and to-dos: add and edit them here, check them off here or on the
//  Home Screen widgets. Checked to-dos clear at midnight.
//

import SwiftUI
import WidgetKit

func reloadRoutineWidgets() {
    WidgetCenter.shared.reloadTimelines(ofKind: "EbbHabits")
    WidgetCenter.shared.reloadTimelines(ofKind: "EbbTodo")
    WidgetCenter.shared.reloadTimelines(ofKind: "EbbHabitsRing")
}

// MARK: - Habits

struct HabitsView: View {
    @Environment(LauncherStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    /// Every habit, archived ones too, so saving never drops any.
    @State private var all = HabitStore.loadAll()
    @State private var newName = ""
    @State private var editing: Habit?
    @State private var showArchived = false
    @State private var showingPlus = false

    /// Free accounts get three active habits; Plus has no limit.
    private var canAdd: Bool { store.isPlus || active.count < EbbPlus.freeHabits }

    private var active: [Habit] { all.filter { !$0.isArchived } }
    private var archived: [Habit] { all.filter(\.isArchived) }
    private var dueToday: [Habit] { active.filter { $0.isExpected(on: .now) } }
    private var restDay: [Habit] { active.filter { !$0.isExpected(on: .now) } }
    private var needsTune: [Habit] { active.filter { $0.tune() != nil } }
    private var unusedAuto: [HabitAuto] {
        HabitAuto.allCases.filter { kind in !all.contains { $0.auto == kind } }
    }

    var body: some View {
        list
        .navigationTitle("Habits")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
        .onChange(of: scenePhase) { _, phase in
            // Habits may have been checked off on the widget.
            if phase == .active { reload() }
        }
        .sheet(isPresented: $showingPlus) {
            NavigationStack { EbbPlusView() }
                .ebbColorScheme()
        }
        .sheet(item: $editing) { habit in
            HabitEditor(habit: habit) { saved in
                if let index = all.firstIndex(where: { $0.id == saved.id }) { all[index] = saved } else { all.append(saved) }
                save()
            }
        }
    }

    private var list: some View {
        List {
            Section {
                if canAdd {
                    HStack {
                        TextField("New habit, like Read 10 pages", text: $newName)
                            .submitLabel(.done)
                            .onSubmit(add)
                        Button("Add", action: add)
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } else {
                    Button { showingPlus = true } label: {
                        HStack {
                            Label("Add more habits", systemImage: "plus")
                            Spacer()
                            PlusBadge()
                        }
                    }
                }
            } footer: {
                // The tip only makes sense once there's a habit to tap.
                let tip = active.isEmpty ? "" : "Tap a habit's name for its history and options."
                Text(store.isPlus
                     ? tip
                     : "\(min(active.count, EbbPlus.freeHabits)) of \(EbbPlus.freeHabits) free habits. \(tip)")
            }

            if active.isEmpty {
                Section {
                    Label("No habits yet. Add your own above, or start small with one below.", systemImage: "checklist")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if !needsTune.isEmpty {
                Section {
                    ForEach(needsTune) { habit in
                        NavigationLink {
                            HabitDetailView(habitID: habit.id)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(habit.name)
                                    Text(habit.tune()?.title ?? "")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: habit.tune()?.kind == .smaller ? "arrow.down.right.circle" : "arrow.up.right.circle")
                                    .foregroundStyle(.indigo)
                            }
                        }
                    }
                } header: {
                    Text("Tune-ups")
                } footer: {
                    Text("Habits stick when they're just hard enough. Tap one to adjust it.")
                }
            }

            if !dueToday.isEmpty {
                Section("Today") {
                    ForEach(dueToday) { habit in row(habit) }
                        .onMove { move($0, $1, within: dueToday) }
                }
            }

            if !restDay.isEmpty {
                Section("Not today") {
                    ForEach(restDay) { habit in row(habit) }
                        .onMove { move($0, $1, within: restDay) }
                }
            }

            if active.count < 3, !unusedStarters.isEmpty {
                Section {
                    ForEach(unusedStarters.prefix(4)) { starter in
                        Button {
                            addStarter(starter)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(starter.name).foregroundStyle(.primary)
                                    Text("After \(starter.cue) · start with: \(starter.tiny.lowercased())")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "plus.circle")
                            }
                        }
                    }
                } header: {
                    Text("Small starts")
                } footer: {
                    Text("Tiny habits tied to something you already do are the ones that stick.")
                }
            }

            if !unusedAuto.isEmpty, canAdd {
                Section {
                    ForEach(unusedAuto) { kind in
                        Button {
                            addAuto(kind)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(kind.defaultName).foregroundStyle(.primary)
                                    Text(kind.detail).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "plus.circle")
                            }
                        }
                    }
                } header: {
                    Text("Automatic habits")
                } footer: {
                    Text("Ebb ticks these off from what it sees, so there's nothing to check.")
                }
            }

            if !archived.isEmpty {
                Section {
                    DisclosureGroup("Archived (\(archived.count))", isExpanded: $showArchived) {
                        ForEach(archived) { habit in
                            HStack {
                                Text(habit.name).foregroundStyle(.secondary)
                                Spacer()
                                Text("\(habit.completions.count) days").font(.caption).foregroundStyle(.tertiary)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Delete", role: .destructive) { delete(habit) }
                                Button("Restore") { setArchived(habit, false) }.tint(.indigo)
                            }
                        }
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            if active.count > 1 { EditButton() }
        }
    }

    private func row(_ habit: Habit) -> some View {
        HabitRow(habit: habit, onToggle: { toggle(habit) })
            .swipeActions(edge: .trailing) {
                Button("Archive") { setArchived(habit, true) }.tint(.gray)
                Button("Edit") { editing = habit }.tint(.indigo)
            }
    }

    private func reload() {
        all = HabitStore.loadAll()
        HabitReminders.schedule(all)
    }

    /// Opens the editor so the new habit can be made small and tied to a cue.
    private func add() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        guard canAdd else { showingPlus = true; return }
        editing = Habit(name: name, createdAt: .now, allowsSkip: true)
        newName = ""
    }

    private func addStarter(_ starter: HabitStarters.Starter) {
        guard canAdd else { showingPlus = true; return }
        editing = Habit(name: starter.name, createdAt: .now, allowsSkip: true, cue: starter.cue, tinyVersion: starter.tiny)
    }

    private var unusedStarters: [HabitStarters.Starter] {
        HabitStarters.all.filter { starter in !all.contains { $0.name == starter.name } }
    }

    private func addAuto(_ kind: HabitAuto) {
        guard canAdd else { showingPlus = true; return }
        var habit = Habit(name: kind.defaultName, createdAt: .now, allowsSkip: true, auto: kind)
        habit.syncAuto()
        all.append(habit)
        save()
    }

    private func toggle(_ habit: Habit) {
        guard habit.auto == nil, let index = all.firstIndex(where: { $0.id == habit.id }) else { return }
        all[index].toggle(on: .now)
        save()
    }

    /// Reorders within one section, keeping everything else where it is.
    private func move(_ from: IndexSet, _ to: Int, within section: [Habit]) {
        var reordered = section
        reordered.move(fromOffsets: from, toOffset: to)
        let ids = Set(section.map(\.id))
        var queue = reordered[...]
        all = all.map { ids.contains($0.id) ? (queue.popFirst() ?? $0) : $0 }
        save()
    }

    private func setArchived(_ habit: Habit, _ archived: Bool) {
        guard let index = all.firstIndex(where: { $0.id == habit.id }) else { return }
        // Restoring counts as adding one back.
        if !archived, !canAdd { showingPlus = true; return }
        all[index].isArchived = archived
        save()
    }

    private func delete(_ habit: Habit) {
        all.removeAll { $0.id == habit.id }
        save()
    }

    private func save() {
        HabitStore.save(all)
        reloadRoutineWidgets()
    }
}

// MARK: - Habit editor

// MARK: - Habit history

// MARK: - To-dos
