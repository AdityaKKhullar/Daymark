import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SemesterEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCreatedAt: Date

    @State private var name: String
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var notes: String

    let onSave: (StudySemester) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        semester: StudySemester? = nil,
        onSave: @escaping (StudySemester) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (semester == nil)
        self.existingId = semester?.id
        self.existingCreatedAt = semester?.createdAt ?? Date()
        let today = Date()
        let defaultEnd = Calendar.current.date(byAdding: .month, value: 4, to: today) ?? today

        self._name = State(initialValue: semester?.name ?? "")
        self._startDate = State(initialValue: semester?.startDate.toDate() ?? today)
        self._endDate = State(initialValue: semester?.endDate.toDate() ?? defaultEnd)
        self._notes = State(initialValue: semester?.notes ?? "")
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add Semester" : "Edit Semester")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Semester Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Semester 4, Spring 2027", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Start Date")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $startDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onChange(of: startDate) { _, newValue in
                            if endDate < newValue { endDate = newValue }
                        }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("End Date")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $endDate, in: startDate..., displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Notes (Optional)")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Key dates, breaks, or focus", text: $notes)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            Divider().opacity(0.45)

            HStack {
                if let onDelete {
                    Button("Delete", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(.red)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(Theme.secondaryInk)

                Button(isNew ? "Add Semester" : "Save") {
                    let semester = StudySemester(
                        id: existingId ?? UUID(),
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        startDate: DateKey(date: startDate),
                        endDate: DateKey(date: max(endDate, startDate)),
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                        createdAt: existingCreatedAt
                    )
                    onSave(semester)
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
        .frame(width: 440)
        .background(Theme.surface)
    }
}

struct StudySubjectEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCoverFilename: String?
    private let existingCoverURL: URL?
    private let existingCreatedAt: Date
    private let semesters: [StudySemester]

    @State private var name: String
    @State private var code: String
    @State private var instructor: String
    @State private var credits: String
    @State private var kind: StudySubjectKind
    @State private var semesterId: UUID?
    @State private var color: AccentTag
    @State private var meetingDays: Set<String>
    @State private var timeSlot: String
    @State private var periodLabel: String
    @State private var notes: String
    @State private var pickedCoverURL: URL? = nil
    @State private var removeExistingCover = false

    let onSave: (StudySubject, URL?, Bool) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        subject: StudySubject? = nil,
        existingCoverURL: URL? = nil,
        defaultKind: StudySubjectKind = .core,
        defaultSemesterId: UUID? = nil,
        semesters: [StudySemester],
        onSave: @escaping (StudySubject, URL?, Bool) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (subject == nil)
        self.existingId = subject?.id
        self.existingCoverFilename = subject?.coverFilename
        self.existingCoverURL = existingCoverURL
        self.existingCreatedAt = subject?.createdAt ?? Date()
        self.semesters = semesters

        self._name = State(initialValue: subject?.name ?? "")
        self._code = State(initialValue: subject?.code ?? "")
        self._instructor = State(initialValue: subject?.instructor ?? "")
        self._credits = State(initialValue: subject?.credits ?? "")
        self._kind = State(initialValue: subject?.kind ?? defaultKind)
        self._semesterId = State(initialValue: subject?.semesterId ?? defaultSemesterId)
        self._color = State(initialValue: subject?.color ?? (defaultKind == .extra ? .slate : .sage))
        self._meetingDays = State(initialValue: Set(subject?.meetingDays ?? []))
        self._timeSlot = State(initialValue: subject?.timeSlot ?? "")
        self._periodLabel = State(initialValue: subject?.periodLabel ?? "")
        self._notes = State(initialValue: subject?.notes ?? "")
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var previewCoverURL: URL? {
        if let pickedCoverURL { return pickedCoverURL }
        if removeExistingCover { return nil }
        return existingCoverURL
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                Text(isNew ? (kind == .extra ? "Add Extra Course" : "Add Subject") : (kind == .extra ? "Edit Extra Course" : "Edit Subject"))
                    .font(Theme.font(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)

                // Cover photo picker
                VStack(alignment: .leading, spacing: 6) {
                    Text("Cover Photo")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)

                    ZStack(alignment: .bottomTrailing) {
                        if let url = previewCoverURL, let img = NSImage(contentsOf: url) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(height: 118)
                                .frame(maxWidth: .infinity)
                                .clipped()
                        } else {
                            LinearGradient(
                                colors: [Theme.color(for: color).opacity(0.32), Theme.color(for: color).opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .frame(height: 118)
                            .overlay(
                                VStack(spacing: 5) {
                                    Image(systemName: "photo")
                                        .font(.system(size: 20, weight: .light))
                                        .foregroundStyle(Theme.color(for: color))
                                    Text("Add a cover image")
                                        .font(Theme.font(size: 11.5))
                                        .foregroundStyle(Theme.secondaryInk)
                                }
                            )
                        }

                        HStack(spacing: 6) {
                            if previewCoverURL != nil {
                                Button("Remove") {
                                    pickedCoverURL = nil
                                    removeExistingCover = true
                                }
                                .buttonStyle(.plain)
                                .font(Theme.font(size: 11, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(.black.opacity(0.6)))
                            }
                            Button(previewCoverURL == nil ? "Choose Cover…" : "Change…") {
                                chooseCoverImage()
                            }
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 11, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(.black.opacity(0.68)))
                        }
                        .padding(10)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Theme.hairline, lineWidth: 1)
                    )
                }

                HStack(spacing: 4) {
                    ForEach(StudySubjectKind.allCases) { option in
                        let selected = kind == option
                        Button {
                            kind = option
                        } label: {
                            Text(option.label)
                                .font(Theme.font(size: 12, weight: selected ? .medium : .regular))
                                .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Theme.surface : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, lineWidth: 0.8))

                VStack(alignment: .leading, spacing: 5) {
                    Text(kind == .extra ? "Course Name" : "Subject Name")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    TextField(kind == .extra ? "e.g. Machine Learning Specialization" : "e.g. Political Science - I", text: $name)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13.5))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                // Class days multi-select pills
                VStack(alignment: .leading, spacing: 6) {
                    Text("Class Days (Optional)")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    HStack(spacing: 6) {
                        ForEach(StudySubject.allWeekdays, id: \.self) { day in
                            let selected = meetingDays.contains(day)
                            let tint = StudyDayPalette.color(for: day)
                            Button {
                                if selected { meetingDays.remove(day) } else { meetingDays.insert(day) }
                            } label: {
                                Text(String(day.prefix(3)))
                                    .font(Theme.font(size: 11, weight: selected ? .medium : .regular))
                                    .foregroundStyle(selected ? .white : Theme.secondaryInk)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(selected ? tint : Theme.subtleFill))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Class Time (Optional)")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("e.g. 9:30 AM to 10:30 AM", text: $timeSlot)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Period / Slot (Optional)")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("e.g. Period 1", text: $periodLabel)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(kind == .extra ? "Provider / Code" : "Course Code")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField(kind == .extra ? "e.g. Coursera, Audit" : "e.g. POL 101", text: $code)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Credits / Hours")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("e.g. 4", text: $credits)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Instructor (Optional)")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("Instructor or mentor", text: $instructor)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }

                    if !semesters.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Semester")
                                .font(Theme.font(size: 11.5, weight: .medium))
                                .foregroundStyle(Theme.secondaryInk)
                            Menu {
                                Button("None") { semesterId = nil }
                                Divider()
                                ForEach(semesters) { sem in
                                    Button {
                                        semesterId = sem.id
                                    } label: {
                                        if semesterId == sem.id {
                                            Label(sem.name, systemImage: "checkmark")
                                        } else {
                                            Text(sem.name)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Text(semesters.first(where: { $0.id == semesterId })?.name ?? "None")
                                        .font(Theme.font(size: 12.5, weight: .medium))
                                        .foregroundStyle(semesterId == nil ? Theme.secondaryInk : Theme.ink)
                                        .lineLimit(1)
                                    Spacer()
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                            }
                            .menuStyle(.borderlessButton)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Color Tag")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    HStack(spacing: 10) {
                        ForEach(AccentTag.allCases) { tag in
                            let selected = color == tag
                            Button {
                                color = tag
                            } label: {
                                Circle()
                                    .fill(Theme.color(for: tag))
                                    .frame(width: 20, height: 20)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Theme.ink, lineWidth: selected ? 2 : 0)
                                            .padding(-2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Notes (Optional)")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    TextField("Syllabus link, textbook, room number", text: $notes)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                Divider().opacity(0.45)

                HStack {
                    if let onDelete {
                        Button("Delete", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(.red)
                    }
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.secondaryInk)

                    Button(isNew ? (kind == .extra ? "Add Course" : "Add Subject") : "Save") {
                        let orderedDays = StudySubject.allWeekdays.filter { meetingDays.contains($0) }
                        let item = StudySubject(
                            id: existingId ?? UUID(),
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            code: code.trimmingCharacters(in: .whitespacesAndNewlines),
                            instructor: instructor.trimmingCharacters(in: .whitespacesAndNewlines),
                            credits: credits.trimmingCharacters(in: .whitespacesAndNewlines),
                            kind: kind,
                            semesterId: semesterId,
                            color: color,
                            coverFilename: removeExistingCover ? nil : existingCoverFilename,
                            meetingDays: orderedDays,
                            timeSlot: timeSlot.trimmingCharacters(in: .whitespacesAndNewlines),
                            periodLabel: periodLabel.trimmingCharacters(in: .whitespacesAndNewlines),
                            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                            createdAt: existingCreatedAt
                        )
                        onSave(item, pickedCoverURL, removeExistingCover && pickedCoverURL == nil)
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
        }
        .frame(width: 490)
        .frame(maxHeight: 680)
        .background(Theme.surface)
    }

    private func chooseCoverImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Choose Cover"
        if panel.runModal() == .OK, let url = panel.url {
            pickedCoverURL = url
            removeExistingCover = false
        }
    }
}

enum StudyDayPalette {
    static func color(for day: String) -> Color {
        switch day {
        case "Monday": return Theme.color(for: .plum)
        case "Tuesday": return Theme.color(for: .amber)
        case "Wednesday": return Theme.color(for: .rose)
        case "Thursday": return Theme.color(for: .graphite)
        case "Friday": return Theme.color(for: .slate)
        case "Saturday": return Theme.accent
        default: return Theme.secondaryInk
        }
    }
}

struct StudyTaskEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCompleted: Bool
    private let existingCreatedAt: Date
    private let subjects: [StudySubject]

    @State private var title: String
    @State private var date: Date
    @State private var subjectId: UUID?
    @State private var notes: String

    let onSave: (StudyTask) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        task: StudyTask? = nil,
        defaultDate: DateKey,
        subjects: [StudySubject],
        onSave: @escaping (StudyTask) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (task == nil)
        self.existingId = task?.id
        self.existingCompleted = task?.isCompleted ?? false
        self.existingCreatedAt = task?.createdAt ?? Date()
        self.subjects = subjects

        self._title = State(initialValue: task?.title ?? "")
        self._date = State(initialValue: (task?.date ?? defaultDate).toDate())
        self._subjectId = State(initialValue: task?.subjectId)
        self._notes = State(initialValue: task?.notes ?? "")
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add Study Task" : "Edit Study Task")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Task")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Solve problem set 3, Read chapter 5", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Date")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $date, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Subject / Course")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    SubjectMenuPicker(subjects: subjects, selectedId: $subjectId)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Notes (Optional)")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Pages, links, or details", text: $notes)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            Divider().opacity(0.45)

            HStack {
                if let onDelete {
                    Button("Delete", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(.red)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(Theme.secondaryInk)

                Button(isNew ? "Add Task" : "Save") {
                    let task = StudyTask(
                        id: existingId ?? UUID(),
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        date: DateKey(date: date),
                        subjectId: subjectId,
                        isCompleted: existingCompleted,
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                        createdAt: existingCreatedAt
                    )
                    onSave(task)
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
        .frame(width: 440)
        .background(Theme.surface)
    }
}

struct StudyAssessmentEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCompleted: Bool
    private let existingCreatedAt: Date
    private let subjects: [StudySubject]

    @State private var title: String
    @State private var kind: StudyAssessmentKind
    @State private var subjectId: UUID?
    @State private var dueDate: Date
    @State private var dueTime: String
    @State private var notes: String

    let onSave: (StudyAssessment) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        assessment: StudyAssessment? = nil,
        defaultKind: StudyAssessmentKind = .exam,
        defaultDate: DateKey = .today(),
        subjects: [StudySubject],
        onSave: @escaping (StudyAssessment) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (assessment == nil)
        self.existingId = assessment?.id
        self.existingCompleted = assessment?.isCompleted ?? false
        self.existingCreatedAt = assessment?.createdAt ?? Date()
        self.subjects = subjects

        self._title = State(initialValue: assessment?.title ?? "")
        self._kind = State(initialValue: assessment?.kind ?? defaultKind)
        self._subjectId = State(initialValue: assessment?.subjectId)
        self._dueDate = State(initialValue: (assessment?.dueDate ?? defaultDate).toDate())
        self._dueTime = State(initialValue: assessment?.dueTime ?? "")
        self._notes = State(initialValue: assessment?.notes ?? "")
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add Exam or Project" : "Edit \(kind.label)")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            HStack(spacing: 4) {
                ForEach(StudyAssessmentKind.allCases) { option in
                    let selected = kind == option
                    Button {
                        kind = option
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: option.systemImage)
                                .font(.system(size: 11))
                            Text(option.label)
                                .font(Theme.font(size: 12, weight: selected ? .medium : .regular))
                        }
                        .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Theme.surface : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, lineWidth: 0.8))

            VStack(alignment: .leading, spacing: 5) {
                Text("Title")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField(kind == .exam ? "e.g. Midterm Exam, Final Viva" : "e.g. Capstone Report, Research Paper", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(kind == .exam ? "Exam Date" : "Due Date")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $dueDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Time (Optional)")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    TextField("e.g. 09:30 or 14:00", text: $dueTime)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Subject / Course")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                SubjectMenuPicker(subjects: subjects, selectedId: $subjectId)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(kind == .exam ? "Syllabus / Room (Optional)" : "Deliverables / Notes (Optional)")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField(kind == .exam ? "Chapters covered, hall number" : "Requirements, submission portal", text: $notes)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            Divider().opacity(0.45)

            HStack {
                if let onDelete {
                    Button("Delete", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(.red)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(Theme.secondaryInk)

                Button(isNew ? "Add \(kind.label)" : "Save") {
                    let item = StudyAssessment(
                        id: existingId ?? UUID(),
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        kind: kind,
                        subjectId: subjectId,
                        dueDate: DateKey(date: dueDate),
                        dueTime: dueTime.trimmingCharacters(in: .whitespacesAndNewlines),
                        isCompleted: existingCompleted,
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                        createdAt: existingCreatedAt
                    )
                    onSave(item)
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
        .frame(width: 450)
        .background(Theme.surface)
    }
}

struct SubjectMenuPicker: View {
    let subjects: [StudySubject]
    @Binding var selectedId: UUID?

    var body: some View {
        Menu {
            Button("No subject") { selectedId = nil }
            if !subjects.isEmpty {
                Divider()
                ForEach(subjects) { subject in
                    Button {
                        selectedId = subject.id
                    } label: {
                        if selectedId == subject.id {
                            Label(subject.name, systemImage: "checkmark")
                        } else {
                            Text(subject.name)
                        }
                    }
                }
            }
        } label: {
            let current = subjects.first(where: { $0.id == selectedId })
            HStack(spacing: 7) {
                if let current {
                    Circle()
                        .fill(Theme.color(for: current.color))
                        .frame(width: 7, height: 7)
                    Text(current.name)
                        .font(Theme.font(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                } else {
                    Text("No subject")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.secondaryInk)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryInk)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, lineWidth: 0.8))
        }
        .menuStyle(.borderlessButton)
    }
}
