import AppKit
import SwiftUI
import UniformTypeIdentifiers

private enum StudyCalendarMode: String, CaseIterable, Identifiable {
    case month
    case week

    var id: String { rawValue }

    var label: String {
        switch self {
        case .month: return "Month"
        case .week: return "Week"
        }
    }
}

private enum AssessmentFilter: String, CaseIterable, Identifiable {
    case all
    case exams
    case projects

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "All"
        case .exams: return "Exams"
        case .projects: return "Projects"
        }
    }
}

private enum SubjectGalleryTab: String, CaseIterable, Identifiable {
    case subjects
    case extra
    case all

    var id: String { rawValue }

    var label: String {
        switch self {
        case .subjects: return "Subjects"
        case .extra: return "Extra Courses"
        case .all: return "All"
        }
    }

    var systemImage: String {
        switch self {
        case .subjects: return "books.vertical"
        case .extra: return "sparkles"
        case .all: return "square.grid.2x2"
        }
    }
}

struct StudyPlannerView: View {
    @Bindable var store: PlannerStore

    @AppStorage("Daymark.studyCalendarMode") private var calendarModeRaw: String = StudyCalendarMode.month.rawValue
    @State private var selectedDate: DateKey = .today()
    @State private var displayedMonthStart: Date = {
        let cal = Calendar.current
        return cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
    }()
    @State private var selectedSemesterFilterId: UUID? = nil
    @State private var assessmentFilter: AssessmentFilter = .all
    @State private var subjectGalleryTab: SubjectGalleryTab = .subjects
    @State private var showCompletedAssessments = false

    @State private var quickTaskTitle = ""
    @State private var quickTaskSubjectId: UUID? = nil

    @State private var showingAddSemester = false
    @State private var editingSemester: StudySemester? = nil

    @State private var showingAddSubject = false
    @State private var addSubjectDefaultKind: StudySubjectKind = .core
    @State private var editingSubject: StudySubject? = nil

    @State private var showingAddTask = false
    @State private var editingTask: StudyTask? = nil

    @State private var showingAddAssessment = false
    @State private var editingAssessment: StudyAssessment? = nil

    @State private var hoveredSemesterId: UUID? = nil
    @State private var hoveredSubjectId: UUID? = nil
    @State private var hoveredTaskId: UUID? = nil
    @State private var hoveredAssessmentId: UUID? = nil
    @State private var hoveredDayKey: DateKey? = nil

    private let calendar = Calendar.current

    private var calendarMode: StudyCalendarMode {
        StudyCalendarMode(rawValue: calendarModeRaw) ?? .month
    }

    private var activeSem: StudySemester? {
        store.activeSemester(on: .today())
    }

    private var sortedSemesters: [StudySemester] {
        store.sortedSemesters()
    }

    private var filteredCoreSubjects: [StudySubject] {
        store.coreSubjects(semesterId: selectedSemesterFilterId)
    }

    private var extraCourses: [StudySubject] {
        store.extraCourses
    }

    private var allSubjects: [StudySubject] {
        store.studyPlanner.subjects.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var filteredAssessments: [StudyAssessment] {
        let kind: StudyAssessmentKind?
        switch assessmentFilter {
        case .all: kind = nil
        case .exams: kind = .exam
        case .projects: kind = .project
        }
        return store.sortedAssessments(kind: kind, includeCompleted: showCompletedAssessments)
    }

    var body: some View {
        let prefs = store.config.uiPreferences
        return ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header
                if prefs.showStudySubjects {
                    subjectsGallerySection
                }
                if prefs.showStudySemesters {
                    semestersCard
                }
                if prefs.showStudyCalendar {
                    calendarTasksCard
                }
                if prefs.showStudyAssessments {
                    assessmentsCard
                }
                if !prefs.showStudySubjects && !prefs.showStudySemesters && !prefs.showStudyCalendar && !prefs.showStudyAssessments {
                    PlannerCard(padding: 36) {
                        VStack(spacing: 8) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 24, weight: .light))
                                .foregroundStyle(Theme.tertiaryInk)
                            Text("All sections on Study Planner are hidden")
                                .font(Theme.font(size: 14, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Text("Turn panels back on in Settings under Customize.")
                                .font(Theme.font(size: 12.5))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
        .sheet(isPresented: $showingAddSemester) {
            SemesterEditorSheet { semester in
                store.addSemester(semester)
            }
        }
        .sheet(item: $editingSemester) { semester in
            SemesterEditorSheet(semester: semester) { updated in
                store.updateSemester(updated)
            } onDelete: {
                if selectedSemesterFilterId == semester.id {
                    selectedSemesterFilterId = nil
                }
                store.deleteSemester(semester.id)
            }
        }
        .sheet(isPresented: $showingAddSubject) {
            StudySubjectEditorSheet(
                defaultKind: addSubjectDefaultKind,
                defaultSemesterId: addSubjectDefaultKind == .core ? (selectedSemesterFilterId ?? activeSem?.id) : nil,
                semesters: sortedSemesters
            ) { subject, coverURL, _ in
                store.addStudySubject(subject)
                if let coverURL {
                    store.setStudySubjectCover(subject.id, from: coverURL)
                }
            }
        }
        .sheet(item: $editingSubject) { subject in
            StudySubjectEditorSheet(
                subject: subject,
                existingCoverURL: store.studyCoverURL(for: subject),
                semesters: sortedSemesters
            ) { updated, coverURL, shouldRemoveCover in
                store.updateStudySubject(updated)
                if let coverURL {
                    store.setStudySubjectCover(updated.id, from: coverURL)
                } else if shouldRemoveCover {
                    store.removeStudySubjectCover(updated.id)
                }
            } onDelete: {
                if quickTaskSubjectId == subject.id { quickTaskSubjectId = nil }
                store.deleteStudySubject(subject.id)
            }
        }
        .sheet(isPresented: $showingAddTask) {
            StudyTaskEditorSheet(defaultDate: selectedDate, subjects: allSubjects) { task in
                store.addStudyTask(task)
                selectDate(task.date)
            }
        }
        .sheet(item: $editingTask) { task in
            StudyTaskEditorSheet(task: task, defaultDate: task.date, subjects: allSubjects) { updated in
                store.updateStudyTask(updated)
                selectDate(updated.date)
            } onDelete: {
                store.deleteStudyTask(task.id)
            }
        }
        .sheet(isPresented: $showingAddAssessment) {
            StudyAssessmentEditorSheet(defaultDate: selectedDate, subjects: allSubjects) { item in
                store.addStudyAssessment(item)
            }
        }
        .sheet(item: $editingAssessment) { item in
            StudyAssessmentEditorSheet(assessment: item, subjects: allSubjects) { updated in
                store.updateStudyAssessment(updated)
            } onDelete: {
                store.deleteStudyAssessment(item.id)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Study Planner")
                        .font(Theme.font(size: 30, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(Theme.ink)

                    if let activeSem {
                        Text(activeSem.name.uppercased())
                            .font(Theme.font(size: 9.5, weight: .medium))
                            .tracking(0.9)
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.accentSoft))
                    }
                }

                Text(activeSem.map { "\($0.dateRangeLabel)" } ?? "Plan semesters, subjects, study tasks, and upcoming deadlines")
                    .font(Theme.font(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
            }

            Spacer()

            Button {
                showingAddAssessment = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Exam / Project")
                        .font(Theme.font(size: 12.5, weight: .medium))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button {
                showingAddTask = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Study Task")
                        .font(Theme.font(size: 12.5, weight: .medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Semesters

    private var semestersCard: some View {
        PlannerCard(padding: 24) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Semesters")
                            .font(Theme.font(size: 17, weight: .bold))
                            .tracking(-0.2)
                            .foregroundStyle(Theme.ink)
                        Text("Set your semester timeframes and click a semester to filter subjects.")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    if selectedSemesterFilterId != nil {
                        Button("Show All Subjects") {
                            selectedSemesterFilterId = nil
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    }

                    secondaryAddButton(title: "Add Semester") {
                        showingAddSemester = true
                    }
                }

                if sortedSemesters.isEmpty {
                    Text("No semesters added yet. Create a timeframe to track semester progress and organize subjects.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 12) {
                        ForEach(sortedSemesters) { sem in
                            semesterRow(sem)
                        }
                    }
                }
            }
        }
    }

    private func semesterRow(_ sem: StudySemester) -> some View {
        let status = sem.status(on: .today())
        let progress = sem.progress(on: .today())
        let isSelected = selectedSemesterFilterId == sem.id
        let isHovered = hoveredSemesterId == sem.id
        let subjectCount = store.coreSubjects(semesterId: sem.id).count

        let statusColor: Color = {
            switch status {
            case .active: return Theme.accent
            case .upcoming: return Theme.color(for: .slate)
            case .completed: return Theme.tertiaryInk
            }
        }()

        let timingText: String = {
            switch status {
            case .active:
                let left = sem.daysRemaining(from: .today())
                return left == 0 ? "Ends today" : "\(left) days left"
            case .upcoming:
                let days = sem.daysUntilStart(from: .today())
                return days == 1 ? "Starts tomorrow" : "Starts in \(days) days"
            case .completed:
                return "Completed"
            }
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    selectedSemesterFilterId = isSelected ? nil : sem.id
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(sem.name)
                                    .font(Theme.font(size: 14, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                Text(status.label)
                                    .font(Theme.font(size: 10, weight: .medium))
                                    .foregroundStyle(statusColor)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(statusColor.opacity(0.14)))
                            }
                            Text("\(sem.dateRangeLabel)  |  \(subjectCount) \(subjectCount == 1 ? "subject" : "subjects")")
                                .font(Theme.font(size: 11.5))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Text(timingText)
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(status == .active ? Theme.accent : Theme.secondaryInk)
                    .monospacedDigit()

                HStack(spacing: 8) {
                    Button {
                        editingSemester = sem
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Edit semester")

                    Button {
                        if selectedSemesterFilterId == sem.id { selectedSemesterFilterId = nil }
                        store.deleteSemester(sem.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Delete semester")
                }
                .opacity(isHovered ? 1 : 0)
                .frame(width: 38, alignment: .trailing)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.subtleFill)
                        .frame(height: 5)
                    Capsule()
                        .fill(statusColor)
                        .frame(width: max(progress > 0 ? 6 : 0, geo.size.width * progress), height: 5)
                }
            }
            .frame(height: 5)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? Theme.accentSoft.opacity(0.6) : Theme.subtleFill.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? Theme.accent.opacity(0.45) : Theme.hairline, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredSemesterId = inside ? sem.id : (hoveredSemesterId == sem.id ? nil : hoveredSemesterId)
        }
    }

    // MARK: - Calendar & Tasks

    private var calendarTitle: String {
        let formatter = DateFormatter()
        if calendarMode == .month {
            formatter.dateFormat = "MMMM yyyy"
            return formatter.string(from: displayedMonthStart)
        } else {
            let days = weekGridDays
            guard let first = days.first?.toDate(), let last = days.last?.toDate() else { return "" }
            formatter.dateFormat = "d MMM"
            let startLabel = formatter.string(from: first)
            formatter.dateFormat = "d MMM yyyy"
            return "\(startLabel) to \(formatter.string(from: last))"
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let start = max(0, calendar.firstWeekday - 1)
        return Array(symbols[start...]) + Array(symbols[..<start])
    }

    private var monthGridDays: [(dateKey: DateKey, inMonth: Bool)] {
        guard let monthRange = calendar.range(of: .day, in: .month, for: displayedMonthStart),
              let firstWeekdayOfMonth = calendar.dateComponents([.weekday], from: displayedMonthStart).weekday else {
            return []
        }

        let leadingOffset = (firstWeekdayOfMonth - calendar.firstWeekday + 7) % 7
        var result: [(dateKey: DateKey, inMonth: Bool)] = []

        if leadingOffset > 0 {
            for i in stride(from: leadingOffset, through: 1, by: -1) {
                if let date = calendar.date(byAdding: .day, value: -i, to: displayedMonthStart) {
                    result.append((DateKey(date: date, calendar: calendar), false))
                }
            }
        }

        for offset in 0..<monthRange.count {
            if let date = calendar.date(byAdding: .day, value: offset, to: displayedMonthStart) {
                result.append((DateKey(date: date, calendar: calendar), true))
            }
        }

        let remainder = result.count % 7
        if remainder != 0 {
            let needed = 7 - remainder
            let lastDate = calendar.date(byAdding: .day, value: monthRange.count - 1, to: displayedMonthStart) ?? displayedMonthStart
            for i in 1...needed {
                if let date = calendar.date(byAdding: .day, value: i, to: lastDate) {
                    result.append((DateKey(date: date, calendar: calendar), false))
                }
            }
        }

        return result
    }

    private var weekGridDays: [DateKey] {
        let anchor = selectedDate.toDate(calendar: calendar)
        let weekday = calendar.component(.weekday, from: anchor)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        guard let weekStart = calendar.date(byAdding: .day, value: -offset, to: anchor) else {
            return [selectedDate]
        }
        return (0..<7).compactMap { delta in
            calendar.date(byAdding: .day, value: delta, to: weekStart)
                .map { DateKey(date: $0, calendar: calendar) }
        }
    }

    private var calendarTasksCard: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 20) {
                // Header: Title + period + switcher + Month/Week toggle
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Study Calendar & Tasks")
                            .font(Theme.font(size: 17, weight: .bold))
                            .tracking(-0.2)
                            .foregroundStyle(Theme.ink)
                        Text(calendarTitle)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    // Period navigation
                    HStack(spacing: 2) {
                        Button {
                            shiftCalendar(by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.secondaryInk)
                        .help(calendarMode == .month ? "Previous month" : "Previous week")

                        Button("Today") {
                            jumpToToday()
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10)
                        .frame(height: 28)

                        Button {
                            shiftCalendar(by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.secondaryInk)
                        .help(calendarMode == .month ? "Next month" : "Next week")
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))

                    // Month / Week toggle
                    HStack(spacing: 2) {
                        ForEach(StudyCalendarMode.allCases) { mode in
                            let selected = calendarMode == mode
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    calendarModeRaw = mode.rawValue
                                }
                            } label: {
                                Text(mode.label)
                                    .font(Theme.font(size: 11.5, weight: selected ? .medium : .regular))
                                    .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? Theme.surface : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
                }

                if calendarMode == .month {
                    HStack(alignment: .top, spacing: 22) {
                        monthGridView
                            .frame(maxWidth: .infinity)

                        Divider().opacity(0.4)

                        selectedDayTasksPane
                            .frame(width: 320)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 20) {
                        weekStripView
                        Divider().opacity(0.4)
                        selectedDayTasksPane
                    }
                }
            }
        }
    }

    private var monthGridView: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        let today = DateKey.today()

        return VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol.uppercased())
                        .font(Theme.font(size: 10, weight: .medium))
                        .tracking(0.6)
                        .foregroundStyle(Theme.tertiaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 2)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(monthGridDays.enumerated()), id: \.offset) { _, entry in
                    let dateKey = entry.dateKey
                    let isToday = dateKey == today
                    let isSelected = dateKey == selectedDate
                    let isHovered = hoveredDayKey == dateKey
                    let tasks = store.studyTasks(on: dateKey)
                    let pendingTasks = tasks.filter { !$0.isCompleted }
                    let assessments = store.studyAssessments(on: dateKey)
                    let dayNumber = calendar.component(.day, from: dateKey.toDate(calendar: calendar))

                    Button {
                        selectDate(dateKey)
                    } label: {
                        VStack(spacing: 5) {
                            HStack {
                                Text("\(dayNumber)")
                                    .font(Theme.font(size: 12, weight: isToday || isSelected ? .bold : .regular))
                                    .foregroundStyle(
                                        isToday ? .white : (entry.inMonth ? Theme.ink : Theme.tertiaryInk.opacity(0.6))
                                    )
                                    .monospacedDigit()
                                    .frame(width: 24, height: 24)
                                    .background(Circle().fill(isToday ? Theme.accent : Color.clear))
                                Spacer()
                            }

                            Spacer(minLength: 0)

                            if !tasks.isEmpty || !assessments.isEmpty {
                                HStack(spacing: 3) {
                                    if !pendingTasks.isEmpty {
                                        Circle().fill(Theme.accent).frame(width: 5, height: 5)
                                    } else if !tasks.isEmpty {
                                        Circle().fill(Theme.tertiaryInk.opacity(0.6)).frame(width: 5, height: 5)
                                    }
                                    if assessments.contains(where: { $0.kind == .exam && !$0.isCompleted }) {
                                        Circle().fill(Theme.color(for: .rose)).frame(width: 5, height: 5)
                                    }
                                    if assessments.contains(where: { $0.kind == .project && !$0.isCompleted }) {
                                        Circle().fill(Theme.color(for: .slate)).frame(width: 5, height: 5)
                                    }
                                    Spacer()
                                    let count = tasks.count + assessments.count
                                    if count > 1 {
                                        Text("\(count)")
                                            .font(Theme.font(size: 9.5, weight: .medium))
                                            .foregroundStyle(Theme.tertiaryInk)
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                        .padding(7)
                        .frame(height: 60)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(
                                    isSelected ? Theme.accentSoft.opacity(0.65)
                                    : (isHovered ? Theme.subtleFill : Theme.subtleFill.opacity(entry.inMonth ? 0.45 : 0.16))
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Theme.accent.opacity(0.6) : Theme.hairline.opacity(entry.inMonth ? 0.8 : 0.3), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .onHover { inside in
                        hoveredDayKey = inside ? dateKey : (hoveredDayKey == dateKey ? nil : hoveredDayKey)
                    }
                }
            }
        }
    }

    private var weekStripView: some View {
        let today = DateKey.today()

        return HStack(alignment: .top, spacing: 8) {
            ForEach(weekGridDays, id: \.self) { dateKey in
                let date = dateKey.toDate(calendar: calendar)
                let isToday = dateKey == today
                let isSelected = dateKey == selectedDate
                let tasks = store.studyTasks(on: dateKey)
                let assessments = store.studyAssessments(on: dateKey)

                Button {
                    selectDate(dateKey)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(dayWeekdayShort(date).uppercased())
                                    .font(Theme.font(size: 9.5, weight: .medium))
                                    .tracking(0.6)
                                    .foregroundStyle(isToday ? Theme.accent : Theme.tertiaryInk)
                                Text("\(calendar.component(.day, from: date))")
                                    .font(Theme.font(size: 16, weight: .bold))
                                    .foregroundStyle(isToday ? .white : Theme.ink)
                                    .monospacedDigit()
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(isToday ? Theme.accent : Color.clear))
                            }
                            Spacer()
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(assessments.prefix(2)) { item in
                                Text(item.title)
                                    .font(Theme.font(size: 10, weight: .medium))
                                    .foregroundStyle(item.kind == .exam ? Theme.color(for: .rose) : Theme.color(for: .slate))
                                    .lineLimit(1)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill((item.kind == .exam ? Theme.color(for: .rose) : Theme.color(for: .slate)).opacity(0.14))
                                    )
                            }
                            ForEach(tasks.prefix(3)) { task in
                                Text(task.title)
                                    .font(Theme.font(size: 10))
                                    .strikethrough(task.isCompleted)
                                    .foregroundStyle(task.isCompleted ? Theme.tertiaryInk : Theme.ink)
                                    .lineLimit(1)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 4).fill(Theme.surface.opacity(0.75)))
                            }
                            let overflow = (tasks.count - 3) + (assessments.count - 2)
                            if overflow > 0 {
                                Text("+\(max(0, tasks.count - 3) + max(0, assessments.count - 2)) more")
                                    .font(Theme.font(size: 9.5))
                                    .foregroundStyle(Theme.tertiaryInk)
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .frame(minHeight: 132, alignment: .topLeading)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? Theme.accentSoft.opacity(0.6) : Theme.subtleFill.opacity(0.5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSelected ? Theme.accent.opacity(0.6) : Theme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var selectedDayTasksPane: some View {
        let tasks = store.studyTasks(on: selectedDate)
        let assessments = store.studyAssessments(on: selectedDate)

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selectedDateTitle)
                        .font(Theme.font(size: 14.5, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("\(tasks.count) \(tasks.count == 1 ? "task" : "tasks")")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                }
                Spacer()
                Button {
                    showingAddTask = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 26, height: 26)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accentSoft))
                }
                .buttonStyle(.plain)
                .help("Add task with details")
            }

            // Quick add task
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    TextField("Add a study task…", text: $quickTaskTitle)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 12.5))
                        .onSubmit(submitQuickTask)
                    Button("Add") {
                        submitQuickTask()
                    }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(quickTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Theme.tertiaryInk : Theme.accent)
                    .disabled(quickTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))

                if !allSubjects.isEmpty {
                    SubjectMenuPicker(subjects: allSubjects, selectedId: $quickTaskSubjectId)
                }
            }

            if !assessments.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(assessments) { item in
                        HStack(spacing: 8) {
                            Image(systemName: item.kind.systemImage)
                                .font(.system(size: 10.5))
                                .foregroundStyle(item.kind == .exam ? Theme.color(for: .rose) : Theme.color(for: .slate))
                            Text(item.title)
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            Spacer()
                            Text(item.kind.label)
                                .font(Theme.font(size: 10, weight: .medium))
                                .foregroundStyle(item.kind == .exam ? Theme.color(for: .rose) : Theme.color(for: .slate))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 7)
                                .fill((item.kind == .exam ? Theme.color(for: .rose) : Theme.color(for: .slate)).opacity(0.1))
                        )
                    }
                }
            }

            if tasks.isEmpty {
                Text("No study tasks scheduled for this day.")
                    .font(Theme.font(size: 12))
                    .foregroundStyle(Theme.tertiaryInk)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                        studyTaskRow(task)
                        if index < tasks.count - 1 {
                            Divider().opacity(0.35)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func studyTaskRow(_ task: StudyTask) -> some View {
        let isHovered = hoveredTaskId == task.id
        let subject = store.studySubject(for: task.subjectId)

        return HStack(spacing: 9) {
            Button {
                store.toggleStudyTask(task.id)
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14.5))
                    .foregroundStyle(task.isCompleted ? Theme.accent : Theme.tertiaryInk)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(Theme.font(size: 12.5, weight: .medium))
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? Theme.tertiaryInk : Theme.ink)
                if let subject {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Theme.color(for: subject.color))
                            .frame(width: 6, height: 6)
                        Text(subject.name)
                            .font(Theme.font(size: 10.5))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 7) {
                Button {
                    editingTask = task
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)

                Button {
                    store.deleteStudyTask(task.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
            }
            .opacity(isHovered ? 1 : 0)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredTaskId = inside ? task.id : (hoveredTaskId == task.id ? nil : hoveredTaskId)
        }
    }

    // MARK: - Upcoming Exams & Projects

    private var assessmentsCard: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Upcoming Exams & Projects")
                            .font(Theme.font(size: 17, weight: .bold))
                            .tracking(-0.2)
                            .foregroundStyle(Theme.ink)
                        Text("Keep upcoming exams, vivas, and project deadlines in view.")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    Button {
                        showCompletedAssessments.toggle()
                    } label: {
                        Text(showCompletedAssessments ? "Hide Done" : "Show Done")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(showCompletedAssessments ? Theme.accent : Theme.secondaryInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(showCompletedAssessments ? Theme.accentSoft : Theme.subtleFill))
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 2) {
                        ForEach(AssessmentFilter.allCases) { option in
                            let selected = assessmentFilter == option
                            Button {
                                assessmentFilter = option
                            } label: {
                                Text(option.label)
                                    .font(Theme.font(size: 11.5, weight: selected ? .medium : .regular))
                                    .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Theme.surface : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))

                    secondaryAddButton(title: "Add") {
                        showingAddAssessment = true
                    }
                }

                if filteredAssessments.isEmpty {
                    Text(showCompletedAssessments ? "No exams or projects recorded yet." : "No upcoming exams or projects.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredAssessments.enumerated()), id: \.element.id) { index, item in
                            assessmentRow(item)
                            if index < filteredAssessments.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
    }

    private func assessmentRow(_ item: StudyAssessment) -> some View {
        let isHovered = hoveredAssessmentId == item.id
        let subject = store.studySubject(for: item.subjectId)
        let days = item.daysUntil(from: .today())
        let typeColor = item.kind == .exam ? Theme.color(for: .rose) : Theme.color(for: .slate)
        let countdownColor: Color = {
            if item.isCompleted { return Theme.tertiaryInk }
            if days < 0 { return .red }
            if days <= 3 { return Theme.color(for: .rose) }
            if days <= 7 { return Theme.color(for: .amber) }
            return Theme.secondaryInk
        }()

        return HStack(spacing: 14) {
            Button {
                store.toggleStudyAssessment(item.id)
            } label: {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(item.isCompleted ? Theme.accent : Theme.tertiaryInk)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(item.title)
                        .font(Theme.font(size: 13.5, weight: .medium))
                        .strikethrough(item.isCompleted)
                        .foregroundStyle(item.isCompleted ? Theme.tertiaryInk : Theme.ink)

                    Text(item.kind.label)
                        .font(Theme.font(size: 10, weight: .medium))
                        .foregroundStyle(typeColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(typeColor.opacity(0.14)))
                }

                HStack(spacing: 10) {
                    if let subject {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Theme.color(for: subject.color))
                                .frame(width: 6, height: 6)
                            Text(subject.name)
                                .font(Theme.font(size: 11.5))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }
                    if !item.notes.isEmpty {
                        Text(item.notes)
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.tertiaryInk)
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(shortDateLabel(item.dueDate) + (item.dueTime.isEmpty ? "" : ", \(item.dueTime)"))
                    .font(Theme.font(size: 12, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                Text(item.countdownLabel(from: .today()))
                    .font(Theme.font(size: 11, weight: .medium))
                    .foregroundStyle(countdownColor)
            }

            HStack(spacing: 8) {
                Button {
                    editingAssessment = item
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)

                Button {
                    store.deleteStudyAssessment(item.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
            }
            .opacity(isHovered ? 1 : 0)
            .frame(width: 38, alignment: .trailing)
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredAssessmentId = inside ? item.id : (hoveredAssessmentId == item.id ? nil : hoveredAssessmentId)
        }
    }

    // MARK: - Subjects Gallery View (with customizable cover photos)

    private var gallerySubjects: [StudySubject] {
        switch subjectGalleryTab {
        case .subjects:
            return filteredCoreSubjects
        case .extra:
            return extraCourses
        case .all:
            return (filteredCoreSubjects + extraCourses)
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    private var subjectsGallerySection: some View {
        let items = gallerySubjects
        let columns = [GridItem(.adaptive(minimum: 205, maximum: 260), spacing: 16, alignment: .top)]

        return VStack(alignment: .leading, spacing: 18) {
            // Gallery tab bar & add action
            HStack(alignment: .center, spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(SubjectGalleryTab.allCases) { tab in
                        let selected = subjectGalleryTab == tab
                        Button {
                            withAnimation(.easeOut(duration: 0.14)) {
                                subjectGalleryTab = tab
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tab.systemImage)
                                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                Text(tab.label)
                                    .font(Theme.font(size: 12, weight: selected ? .medium : .regular))
                            }
                            .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? Theme.surface : Color.clear)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(selected ? Theme.hairline : Color.clear, lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))

                if let semFilter = selectedSemesterFilterId, let sem = store.studySemester(for: semFilter) {
                    HStack(spacing: 5) {
                        Text(sem.name)
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.accent)
                        Button {
                            selectedSemesterFilterId = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Theme.accentSoft))
                }

                Spacer()

                secondaryAddButton(title: subjectGalleryTab == .extra ? "Add Course" : "Add Subject") {
                    addSubjectDefaultKind = (subjectGalleryTab == .extra) ? .extra : .core
                    showingAddSubject = true
                }
            }

            if items.isEmpty {
                PlannerCard(padding: 32) {
                    VStack(spacing: 10) {
                        Image(systemName: "books.vertical")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(Theme.tertiaryInk)
                        Text(subjectGalleryTab == .extra ? "No extra courses added yet" : "No subjects added yet")
                            .font(Theme.font(size: 14, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text("Add your classes with a custom cover photo, meeting days, time slot, and period.")
                            .font(Theme.font(size: 12.5))
                            .foregroundStyle(Theme.secondaryInk)
                        Button(subjectGalleryTab == .extra ? "Add your first course" : "Add your first subject") {
                            addSubjectDefaultKind = (subjectGalleryTab == .extra) ? .extra : .core
                            showingAddSubject = true
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.accent)
                        .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                    ForEach(items) { subject in
                        subjectGalleryCard(subject)
                    }
                }
            }
        }
    }

    private func subjectGalleryCard(_ subject: StudySubject) -> some View {
        let isHovered = hoveredSubjectId == subject.id
        let coverURL = store.studyCoverURL(for: subject)
        let accent = Theme.color(for: subject.color)

        return VStack(alignment: .leading, spacing: 0) {
            // Cover photo header
            ZStack(alignment: .topTrailing) {
                Group {
                    if let coverURL, let img = NSImage(contentsOf: coverURL) {
                        Image(nsImage: img)
                            .resizable()
                            .scaledToFill()
                    } else {
                        LinearGradient(
                            colors: [accent.opacity(0.32), accent.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .overlay(
                            Image(systemName: subject.kind == .extra ? "sparkles" : "book.closed")
                                .font(.system(size: 24, weight: .light))
                                .foregroundStyle(accent.opacity(0.8))
                        )
                    }
                }
                .frame(height: 112)
                .frame(maxWidth: .infinity)
                .clipped()

                // Hover quick actions on cover
                if isHovered {
                    HStack(spacing: 5) {
                        Button {
                            pickCoverForSubject(subject.id)
                        } label: {
                            Image(systemName: "photo")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(.black.opacity(0.62)))
                        }
                        .buttonStyle(.plain)
                        .help("Change cover photo")

                        Button {
                            editingSubject = subject
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(.black.opacity(0.62)))
                        }
                        .buttonStyle(.plain)
                        .help("Edit subject")

                        Button {
                            if quickTaskSubjectId == subject.id { quickTaskSubjectId = nil }
                            store.deleteStudySubject(subject.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(.black.opacity(0.62)))
                        }
                        .buttonStyle(.plain)
                        .help("Delete subject")
                    }
                    .padding(8)
                    .transition(.opacity)
                }
            }

            // Details body
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 7) {
                    Image(systemName: subject.kind == .extra ? "sparkles" : "book.closed.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                    Text(subject.name)
                        .font(Theme.font(size: 13.5, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                }

                if store.config.uiPreferences.showStudyTimetable {
                    if !subject.meetingDays.isEmpty {
                        DayChipFlowLayout(spacing: 5, rowSpacing: 5) {
                            ForEach(subject.meetingDays, id: \.self) { day in
                                Text(day)
                                    .font(Theme.font(size: 10, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.95))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                            .fill(StudyDayPalette.color(for: day))
                                    )
                            }
                        }
                    }

                    if !subject.timeSlot.isEmpty {
                        Text(subject.timeSlot)
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.secondaryInk)
                            .monospacedDigit()
                            .lineLimit(1)
                    }

                    HStack(spacing: 6) {
                        if !subject.periodLabel.isEmpty {
                            Text(subject.periodLabel)
                                .font(Theme.font(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.95))
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                        .fill(accent)
                                )
                        } else if !subject.code.isEmpty {
                            Text(subject.code)
                                .font(Theme.font(size: 10, weight: .medium))
                                .foregroundStyle(accent)
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                        .fill(accent.opacity(0.14))
                                )
                        }

                        if subject.kind == .extra && subjectGalleryTab == .all {
                            Text("Extra")
                                .font(Theme.font(size: 9.5, weight: .medium))
                                .foregroundStyle(Theme.secondaryInk)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background(RoundedRectangle(cornerRadius: 4).fill(Theme.subtleFill))
                        }
                    }
                } else if !subject.code.isEmpty {
                    Text(subject.code)
                        .font(Theme.font(size: 10, weight: .medium))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                .fill(accent.opacity(0.14))
                        )
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isHovered ? accent.opacity(0.55) : Theme.hairline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture {
            editingSubject = subject
        }
        .onHover { inside in
            withAnimation(.easeOut(duration: 0.14)) {
                hoveredSubjectId = inside ? subject.id : (hoveredSubjectId == subject.id ? nil : hoveredSubjectId)
            }
        }
    }

    private func pickCoverForSubject(_ id: UUID) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Choose Cover"
        if panel.runModal() == .OK, let url = panel.url {
            store.setStudySubjectCover(id, from: url)
        }
    }

    // MARK: - Helpers

    private func secondaryAddButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(Theme.font(size: 12, weight: .medium))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func submitQuickTask() {
        let trimmed = quickTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addStudyTask(StudyTask(title: trimmed, date: selectedDate, subjectId: quickTaskSubjectId))
        quickTaskTitle = ""
    }

    private func selectDate(_ key: DateKey) {
        selectedDate = key
        let date = key.toDate(calendar: calendar)
        if let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) {
            displayedMonthStart = monthStart
        }
    }

    private func shiftCalendar(by delta: Int) {
        if calendarMode == .month {
            if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonthStart) {
                displayedMonthStart = next
            }
        } else {
            selectDate(selectedDate.adding(days: delta * 7))
        }
    }

    private func jumpToToday() {
        selectDate(.today())
    }

    private var selectedDateTitle: String {
        if selectedDate == .today() { return "Today" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, d MMM"
        return formatter.string(from: selectedDate.toDate(calendar: calendar))
    }

    private func dayWeekdayShort(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }

    private func shortDateLabel(_ key: DateKey) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: key.toDate(calendar: calendar))
    }
}

private struct DayChipFlowLayout: Layout {
    var spacing: CGFloat = 5
    var rowSpacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + rowSpacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + rowSpacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
