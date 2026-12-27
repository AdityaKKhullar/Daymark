import SwiftUI

struct EventsSectionView: View {
    @Bindable var store: PlannerStore
    @State private var isAdding = false
    @State private var newTime = ""
    @State private var newTitle = ""
    @State private var newNotes = ""
    @State private var hoveredEventId: UUID? = nil
    @State private var editingEvent: ImportantEvent? = nil

    private var dateKey: DateKey { store.selectedDate }
    private var events: [ImportantEvent] {
        (store.dailyRecords[dateKey]?.events ?? []).sorted { $0.sortKey < $1.sortKey }
    }

    var body: some View {
        PlannerCard(padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionHeader(
                        title: "Important Events",
                        systemImage: "calendar.badge.clock"
                    )
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) {
                            isAdding.toggle()
                        }
                    } label: {
                        Image(systemName: isAdding ? "xmark" : "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.secondaryInk)
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(isAdding ? "Cancel" : "Add event")
                }

                if isAdding {
                    VStack(spacing: 7) {
                        HStack(spacing: 8) {
                            TextField("09:30", text: $newTime)
                                .textFieldStyle(.plain)
                                .font(Theme.font(size: 12))
                                .frame(width: 56)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.surface))
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline))

                            TextField("Event title", text: $newTitle)
                                .textFieldStyle(.plain)
                                .font(Theme.font(size: 13))
                                .onSubmit(submitNewEvent)
                        }

                        TextField("Location or short note (optional)", text: $newNotes)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                            .onSubmit(submitNewEvent)

                        HStack {
                            Text("Leave time blank for all-day")
                                .font(Theme.font(size: 10.5))
                                .foregroundStyle(Theme.tertiaryInk)
                            Spacer()
                            Button("Cancel") {
                                resetDraft()
                            }
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.secondaryInk)

                            Button(action: submitNewEvent) {
                                PrimaryButtonLabel(
                                    title: "Add Event",
                                    isEnabled: !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                                    compact: true
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                if events.isEmpty && !isAdding {
                    Text("No events scheduled.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 2)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(events.enumerated()), id: \.element.id) { idx, event in
                            eventRow(event)
                            if idx < events.count - 1 {
                                Divider().opacity(0.45)
                            }
                        }
                    }
                }
            }
        }
        .sheet(item: $editingEvent) { event in
            EventEditorSheet(event: event) { updated in
                store.updateEvent(updated, on: dateKey)
            } onDelete: {
                store.deleteEvent(event.id, on: dateKey)
            }
        }
    }

    private func eventRow(_ event: ImportantEvent) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(event.time.isEmpty ? "ALL DAY" : event.time)
                .font(Theme.font(size: event.time.isEmpty ? 9.5 : 11.5, weight: .semibold))
                .foregroundStyle(event.time.isEmpty ? Theme.tertiaryInk : Theme.accent)
                .frame(width: 48, alignment: .leading)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(Theme.font(size: 13, weight: .medium))
                    .foregroundStyle(Theme.ink)
                if !event.notes.isEmpty {
                    Text(event.notes)
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                }
            }

            Spacer(minLength: 4)

            if hoveredEventId == event.id {
                HStack(spacing: 6) {
                    Button {
                        editingEvent = event
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.deleteEvent(event.id, on: dateKey)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredEventId = inside ? event.id : (hoveredEventId == event.id ? nil : hoveredEventId)
        }
    }

    private func submitNewEvent() {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        store.addEvent(title: title, time: newTime, notes: newNotes, on: dateKey)
        resetDraft()
    }

    private func resetDraft() {
        newTime = ""
        newTitle = ""
        newNotes = ""
        isAdding = false
    }
}

private struct EventEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var event: ImportantEvent
    let onSave: (ImportantEvent) -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Edit Event")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 6) {
                Text("Title")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Event title", text: $event.title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Time (optional, e.g. 14:30)")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("All day", text: $event.time)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Notes")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Location or details", text: $event.notes)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack {
                Button("Delete", role: .destructive) {
                    onDelete()
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                Spacer()
                Button("Cancel") { dismiss() }
                Button {
                    onSave(event)
                    dismiss()
                } label: {
                    PrimaryButtonLabel(
                        title: "Save",
                        isEnabled: !event.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        compact: true
                    )
                }
                .buttonStyle(.plain)
                .disabled(event.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 4)
        }
        .padding(20)
        .frame(width: 340)
    }
}
