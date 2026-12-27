import SwiftUI

struct NotesView: View {
    @Bindable var store: PlannerStore

    @State private var selectedNoteId: UUID? = nil
    @State private var searchText: String = ""
    @State private var selectedTag: String? = nil
    @State private var hoveredNoteId: UUID? = nil

    @State private var showingTaskSheet = false
    @State private var showingReminderSheet = false

    private var use24Hour: Bool { store.config.uiPreferences.use24HourTime }

    private var availableTags: [String] {
        let tags = Set(store.notes.map { $0.tag.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
        return tags.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var filteredNotes: [StandaloneNote] {
        store.sortedNotes(search: searchText, tag: selectedTag)
    }

    private var activeNote: StandaloneNote? {
        if let id = selectedNoteId, let found = store.notes.first(where: { $0.id == id }) {
            return found
        }
        return filteredNotes.first
    }

    var body: some View {
        HStack(spacing: 0) {
            notesListPane
                .frame(width: 286)
                .background(Theme.sidebar.opacity(0.65))

            Divider().opacity(0.6)

            noteEditorPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.canvas)
        }
        .onAppear {
            if selectedNoteId == nil {
                selectedNoteId = filteredNotes.first?.id
            }
        }
        .onDisappear {
            if let id = selectedNoteId {
                store.flushNoteBody(for: id)
            }
        }
        .sheet(isPresented: $showingTaskSheet) {
            if let note = activeNote {
                NoteToTaskSheet(note: note, store: store)
            }
        }
        .sheet(isPresented: $showingReminderSheet) {
            if let note = activeNote {
                NoteToReminderSheet(note: note, noteBody: store.noteBody(for: note.id), store: store)
            }
        }
    }

    // MARK: - Left Notes List Pane

    private var notesListPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notes")
                        .font(Theme.font(size: 22, weight: .bold))
                        .tracking(-0.4)
                        .foregroundStyle(Theme.ink)
                    Text("\(store.notes.count) \(store.notes.count == 1 ? "note" : "notes")")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                }

                Spacer()

                Button {
                    createAndSelectNote()
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .help("New note")
            }
            .padding(.horizontal, 18)
            .padding(.top, 26)

            // Search box
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.tertiaryInk)
                TextField("Search notes…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 12.5))
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
            .padding(.horizontal, 16)

            // Tag filter strip
            if !availableTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        tagChip(label: "All", isSelected: selectedTag == nil) {
                            selectedTag = nil
                        }
                        ForEach(availableTags, id: \.self) { tag in
                            tagChip(label: tag, isSelected: selectedTag == tag) {
                                selectedTag = (selectedTag == tag) ? nil : tag
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            Divider().opacity(0.45)

            if filteredNotes.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "note.text")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(Theme.tertiaryInk)
                    Text(store.notes.isEmpty ? "No notes yet" : "No matching notes")
                        .font(Theme.font(size: 13, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    if store.notes.isEmpty {
                        Button("Create note") {
                            createAndSelectNote()
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(filteredNotes) { note in
                            noteListRow(note)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 16)
                }
            }
        }
    }

    private func tagChip(label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Theme.font(size: 10.5, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? Theme.accent : Theme.secondaryInk)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(isSelected ? Theme.accentSoft : Theme.subtleFill))
        }
        .buttonStyle(.plain)
    }

    private func noteListRow(_ note: StandaloneNote) -> some View {
        let isSelected = activeNote?.id == note.id
        let isHovered = hoveredNoteId == note.id

        return Button {
            if let currentId = selectedNoteId, currentId != note.id {
                store.flushNoteBody(for: currentId)
            }
            selectedNoteId = note.id
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if note.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.color(for: .amber))
                    }
                    Text(note.displayTitle)
                        .font(Theme.font(size: 13, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Spacer()
                    if isHovered {
                        Button {
                            deleteNote(note.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        .buttonStyle(.plain)
                        .help("Delete note")
                    } else {
                        Text(note.shortTimestamp(use24Hour: use24Hour))
                            .font(Theme.font(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                            .monospacedDigit()
                    }
                }

                if !note.preview.isEmpty {
                    Text(note.preview)
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                        .lineLimit(2)
                }

                if !note.tag.isEmpty {
                    Text(note.tag)
                        .font(Theme.font(size: 9.5, weight: .medium))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.accentSoft))
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Theme.surface : (isHovered ? Theme.subtleFill : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(isSelected ? Theme.hairline : Color.clear, lineWidth: 0.9)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            hoveredNoteId = inside ? note.id : (hoveredNoteId == note.id ? nil : hoveredNoteId)
        }
    }

    // MARK: - Right Editor Pane

    @ViewBuilder
    private var noteEditorPane: some View {
        if let note = activeNote {
            let titleBinding = Binding<String>(
                get: { store.notes.first(where: { $0.id == note.id })?.title ?? "" },
                set: { store.updateNoteTitle($0, for: note.id) }
            )
            let tagBinding = Binding<String>(
                get: { store.notes.first(where: { $0.id == note.id })?.tag ?? "" },
                set: { store.updateNoteTag($0, for: note.id) }
            )
            let bodyBinding = Binding<String>(
                get: { store.noteBody(for: note.id) },
                set: { store.setNoteBody($0, for: note.id) }
            )

            VStack(alignment: .leading, spacing: 0) {
                // Action toolbar
                HStack(spacing: 8) {
                    Text("Created \(note.formattedTimestamp(note.createdAt, use24Hour: use24Hour))  |  Updated \(note.formattedTimestamp(note.updatedAt, use24Hour: use24Hour))")
                        .font(Theme.font(size: 11))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()
                        .lineLimit(1)

                    Spacer()

                    toolbarPillButton(title: "Timestamp", icon: "clock") {
                        store.insertTimestampInNote(for: note.id)
                    }
                    .help("Insert current time inside this note")

                    toolbarPillButton(title: "Add Task", icon: "checkmark.circle") {
                        showingTaskSheet = true
                    }
                    .help("Create a To-Do task from this note")

                    toolbarPillButton(title: "Set Reminder", icon: "bell") {
                        showingReminderSheet = true
                    }
                    .help("Schedule a recurring reminder from this note")

                    Button {
                        store.toggleNotePinned(note.id)
                    } label: {
                        Image(systemName: note.isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 11.5))
                            .foregroundStyle(note.isPinned ? Theme.color(for: .amber) : Theme.secondaryInk)
                            .frame(width: 28, height: 28)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Theme.subtleFill))
                    }
                    .buttonStyle(.plain)
                    .help(note.isPinned ? "Unpin note" : "Pin note")

                    Button {
                        deleteNote(note.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.secondaryInk)
                            .frame(width: 28, height: 28)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Theme.subtleFill))
                    }
                    .buttonStyle(.plain)
                    .help("Delete note")
                }
                .padding(.horizontal, 34)
                .padding(.vertical, 16)

                Divider().opacity(0.4)

                VStack(alignment: .leading, spacing: 14) {
                    TextField("Note title", text: titleBinding)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 26, weight: .bold))
                        .foregroundStyle(Theme.ink)

                    HStack(spacing: 8) {
                        Image(systemName: "tag")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.tertiaryInk)
                        TextField("Add tag (e.g. Work, Ideas, Personal)", text: tagBinding)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                            .frame(maxWidth: 260)
                    }

                    Divider().opacity(0.35)

                    ZStack(alignment: .topLeading) {
                        if bodyBinding.wrappedValue.isEmpty {
                            Text("Start writing your note…")
                                .font(Theme.font(size: 14.5))
                                .foregroundStyle(Theme.tertiaryInk)
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                        }

                        TextEditor(text: bodyBinding)
                            .font(Theme.font(size: 14.5))
                            .lineSpacing(6.5)
                            .scrollContentBackground(.hidden)
                            .foregroundStyle(Theme.ink)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, 38)
                .padding(.vertical, 26)
                .frame(maxWidth: 900, alignment: .leading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: "note.text")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(Theme.tertiaryInk)
                Text("Capture quick thoughts anytime")
                    .font(Theme.font(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text("Write timestamped notes and turn any note into a daily task or recurring reminder.")
                    .font(Theme.font(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
                Button {
                    createAndSelectNote()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Create Your First Note")
                            .font(Theme.font(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func toolbarPillButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10.5))
                Text(title)
                    .font(Theme.font(size: 11.5, weight: .medium))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.subtleFill))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func createAndSelectNote() {
        if let currentId = selectedNoteId {
            store.flushNoteBody(for: currentId)
        }
        let created = store.createNote()
        selectedNoteId = created.id
    }

    private func deleteNote(_ id: UUID) {
        let remaining = filteredNotes.filter { $0.id != id }
        store.deleteNote(id)
        if selectedNoteId == id {
            selectedNoteId = remaining.first?.id
        }
    }
}

// MARK: - Convert Note to Task Sheet

private struct NoteToTaskSheet: View {
    @Environment(\.dismiss) private var dismiss
    let note: StandaloneNote
    @Bindable var store: PlannerStore

    @State private var title: String
    @State private var date: Date = Date()
    @State private var isFocus: Bool = false

    init(note: StandaloneNote, store: PlannerStore) {
        self.note = note
        self.store = store
        self._title = State(initialValue: note.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? note.preview : note.title)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Task from Note")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Task Title")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Task title", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Target Date")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $date, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }

                Spacer()

                Button {
                    isFocus.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isFocus ? "star.fill" : "star")
                            .font(.system(size: 12))
                            .foregroundStyle(isFocus ? Theme.color(for: .amber) : Theme.secondaryInk)
                        Text("Priority Focus")
                            .font(Theme.font(size: 12, weight: .medium))
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(isFocus ? Theme.color(for: .amber).opacity(0.16) : Theme.subtleFill))
                }
                .buttonStyle(.plain)
            }

            Divider().opacity(0.45)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(Theme.secondaryInk)
                Button("Add to Today") {
                    let target = DateKey(date: date)
                    store.addTodo(
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        isFocus: isFocus,
                        on: target
                    )
                    store.showToast("Task added for \(target == .today() ? "Today" : target.formattedLong())")
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(canSave ? Theme.accent : Theme.tertiaryInk.opacity(0.4)))
                .disabled(!canSave)
            }
        }
        .padding(24)
        .frame(width: 420)
        .background(Theme.surface)
    }
}

// MARK: - Convert Note to Reminder Sheet

private struct NoteToReminderSheet: View {
    @Environment(\.dismiss) private var dismiss
    let note: StandaloneNote
    @Bindable var store: PlannerStore

    @State private var title: String
    @State private var notes: String
    @State private var time: Date = {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = 9
        comps.minute = 0
        return Calendar.current.date(from: comps) ?? Date()
    }()
    @State private var repeatRule: ReminderRepeat = .daily

    init(note: StandaloneNote, noteBody: String, store: PlannerStore) {
        self.note = note
        self.store = store
        self._title = State(initialValue: note.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Follow up on note" : note.title)
        self._notes = State(initialValue: StandaloneNote.makePreview(from: noteBody))
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Set Reminder from Note")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Reminder Title")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Reminder title", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Time")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Repeat")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Menu {
                        ForEach(ReminderRepeat.allCases) { rule in
                            Button {
                                repeatRule = rule
                            } label: {
                                if repeatRule == rule {
                                    Label(rule.label, systemImage: "checkmark")
                                } else {
                                    Text(rule.label)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(repeatRule.label)
                                .font(Theme.font(size: 12.5, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }
                    .menuStyle(.borderlessButton)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Details (Optional)")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Reminder message", text: $notes)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            Divider().opacity(0.45)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(Theme.secondaryInk)
                Button("Set Reminder") {
                    let comps = Calendar.current.dateComponents([.hour, .minute], from: time)
                    let reminder = CustomReminder(
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                        hour: comps.hour ?? 9,
                        minute: comps.minute ?? 0,
                        repeatRule: repeatRule
                    )
                    store.addReminder(reminder)
                    store.showToast("Reminder scheduled")
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(canSave ? Theme.accent : Theme.tertiaryInk.opacity(0.4)))
                .disabled(!canSave)
            }
        }
        .padding(24)
        .frame(width: 430)
        .background(Theme.surface)
    }
}
