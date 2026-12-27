import AppKit
import SwiftUI
import UniformTypeIdentifiers

private enum ReadingFilterOption: String, CaseIterable, Identifiable {
    case all
    case reading
    case wantToRead
    case finished

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "All"
        case .reading: return "Reading"
        case .wantToRead: return "Want to Read"
        case .finished: return "Finished"
        }
    }
}

private enum ReadingSortOption: String, CaseIterable, Identifiable {
    case status
    case quarterAscending
    case quarterDescending
    case monthAscending
    case monthDescending

    var id: String { rawValue }

    var label: String {
        switch self {
        case .status: return "Status"
        case .quarterAscending: return "Quarter (Q1–Q4)"
        case .quarterDescending: return "Quarter (Q4–Q1)"
        case .monthAscending: return "Month (Jan–Dec)"
        case .monthDescending: return "Month (Dec–Jan)"
        }
    }
}

private struct BookGroupSection: Identifiable {
    let id: String
    let title: String
    let books: [BookItem]
}

struct ReadingListView: View {
    @Bindable var store: PlannerStore

    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var filterOption: ReadingFilterOption = .all
    @State private var sortOption: ReadingSortOption = .status
    @State private var activeNotesBookId: UUID? = nil
    @State private var showingAddBook = false
    @State private var editingBook: BookItem? = nil
    @State private var hoveredBookId: UUID? = nil

    private var currentYear: Int { Calendar.current.component(.year, from: Date()) }
    private var isCurrentYear: Bool { selectedYear == currentYear }

    private var booksForYear: [BookItem] {
        store.books.filter { $0.addedYear == selectedYear || $0.finishedYear == selectedYear }
    }

    private var filteredBooks: [BookItem] {
        let base: [BookItem]
        switch filterOption {
        case .all:
            base = booksForYear
        case .reading:
            base = booksForYear.filter { $0.status == .reading }
        case .wantToRead:
            base = booksForYear.filter { $0.status == .wantToRead }
        case .finished:
            base = booksForYear.filter { $0.status == .finished }
        }
        switch sortOption {
        case .status:
            return base.sorted { a, b in
                if a.status != b.status {
                    let order: [ReadingStatus: Int] = [.reading: 0, .wantToRead: 1, .finished: 2]
                    return (order[a.status] ?? 3) < (order[b.status] ?? 3)
                }
                return a.createdAt > b.createdAt
            }
        case .quarterAscending, .monthAscending:
            return base.sorted { a, b in
                if a.sortDate != b.sortDate { return a.sortDate < b.sortDate }
                return a.createdAt < b.createdAt
            }
        case .quarterDescending, .monthDescending:
            return base.sorted { a, b in
                if a.sortDate != b.sortDate { return a.sortDate > b.sortDate }
                return a.createdAt > b.createdAt
            }
        }
    }

    private var groupedBookSections: [BookGroupSection] {
        switch sortOption {
        case .status:
            return []
        case .quarterAscending, .quarterDescending:
            let grouped = Dictionary(grouping: filteredBooks) { $0.sortQuarter }
            let sortedKeys = sortOption == .quarterAscending
                ? grouped.keys.sorted(by: <)
                : grouped.keys.sorted(by: >)
            return sortedKeys.map { q in
                BookGroupSection(
                    id: q.rawValue,
                    title: "Q\(q.quarter) \(String(q.year))",
                    books: grouped[q] ?? []
                )
            }
        case .monthAscending, .monthDescending:
            let grouped = Dictionary(grouping: filteredBooks) { $0.sortMonth }
            let sortedKeys = sortOption == .monthAscending
                ? grouped.keys.sorted(by: <)
                : grouped.keys.sorted(by: >)
            return sortedKeys.map { m in
                BookGroupSection(
                    id: m.rawValue,
                    title: m.displayTitle,
                    books: grouped[m] ?? []
                )
            }
        }
    }

    private var readInYearCount: Int { store.booksReadCount(in: selectedYear) }
    private var addedInYearCount: Int { store.booksAddedCount(in: selectedYear) }
    private var readingNowCount: Int { booksForYear.filter { $0.status == .reading }.count }
    private var wantToReadCount: Int { booksForYear.filter { $0.status == .wantToRead }.count }

    var body: some View {
        Group {
            if let bookId = activeNotesBookId,
               let book = store.books.first(where: { $0.id == bookId }) {
                BookNotesPage(
                    store: store,
                    book: book,
                    onBack: {
                        store.flushBookNotes(for: bookId)
                        withAnimation(.easeOut(duration: 0.16)) {
                            activeNotesBookId = nil
                        }
                    },
                    onEdit: {
                        editingBook = book
                    }
                )
            } else {
                listView
            }
        }
        .background(Theme.canvas)
        .sheet(isPresented: $showingAddBook) {
            BookEditorSheet(book: nil, defaultYear: selectedYear) { created, coverURL, _ in
                store.addBook(created)
                if let coverURL {
                    store.setBookCover(created.id, from: coverURL)
                }
            }
        }
        .sheet(item: $editingBook) { book in
            BookEditorSheet(
                book: book,
                existingCoverURL: store.bookCoverURL(for: book),
                defaultYear: selectedYear
            ) { updated, coverURL, shouldRemoveCover in
                store.updateBook(updated)
                if let coverURL {
                    store.setBookCover(updated.id, from: coverURL)
                } else if shouldRemoveCover {
                    store.removeBookCover(updated.id)
                }
            } onDelete: {
                if activeNotesBookId == book.id {
                    activeNotesBookId = nil
                }
                store.deleteBook(book.id)
            }
        }
    }

    private var listView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header
                if store.config.uiPreferences.showReadingOverview {
                    summaryRow
                }
                booksCard
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1120, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .onAppear {
            if let preferred = ReadingSortOption(rawValue: store.config.uiPreferences.readingDefaultSort) {
                sortOption = preferred
            }
        }
        .onChange(of: store.config.uiPreferences.readingDefaultSort) { _, newValue in
            if let preferred = ReadingSortOption(rawValue: newValue) {
                sortOption = preferred
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Reading List")
                        .font(Theme.font(size: 30, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(Theme.ink)

                    Text(String(selectedYear))
                        .font(Theme.font(size: 16, weight: .light))
                        .foregroundStyle(Theme.secondaryInk)
                        .monospacedDigit()
                }
                Text("Keep track of intended books, reading timelines, and personal notes.")
                    .font(Theme.font(size: 13.5))
                    .foregroundStyle(Theme.secondaryInk)
            }

            Spacer()

            // Year switcher
            HStack(spacing: 2) {
                Button {
                    selectedYear -= 1
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Previous year")

                Button {
                    selectedYear = currentYear
                } label: {
                    Text("Current")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(isCurrentYear ? Theme.tertiaryInk : Theme.ink)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isCurrentYear)

                Button {
                    selectedYear += 1
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Next year")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))

            Button {
                showingAddBook = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Add Book")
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

    private var summaryRow: some View {
        let annualGoal = store.config.uiPreferences.readingAnnualGoal
        return HStack(spacing: 20) {
            summaryCard(
                label: "Read in \(String(selectedYear))",
                value: annualGoal > 0 ? "\(readInYearCount) / \(annualGoal)" : "\(readInYearCount)",
                tint: Theme.accent,
                icon: "checkmark.circle",
                progress: annualGoal > 0 ? min(1.0, Double(readInYearCount) / Double(annualGoal)) : nil
            )
            summaryCard(label: "Added in \(String(selectedYear))", value: "\(addedInYearCount)", tint: Theme.ink, icon: "plus.circle")
            summaryCard(label: "Reading", value: "\(readingNowCount)", tint: Theme.color(for: .slate), icon: "book")
            summaryCard(label: "Want to Read", value: "\(wantToReadCount)", tint: Theme.color(for: .amber), icon: "bookmark")
        }
    }

    private func summaryCard(label: String, value: String, tint: Color, icon: String, progress: Double? = nil) -> some View {
        PlannerCard(padding: 20) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(label.uppercased())
                        .font(Theme.font(size: 10, weight: .medium))
                        .tracking(0.9)
                        .foregroundStyle(Theme.secondaryInk)
                }
                Text(value)
                    .font(Theme.font(size: 24, weight: .bold))
                    .foregroundStyle(tint)
                    .monospacedDigit()
                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.subtleFill).frame(height: 4)
                            Capsule().fill(tint).frame(width: max(progress > 0 ? 4 : 0, geo.size.width * progress), height: 4)
                        }
                    }
                    .frame(height: 4)
                }
            }
        }
    }

    private var booksCard: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Books")
                        .font(Theme.font(size: 17, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(Theme.ink)

                    Text("\(filteredBooks.count)")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()

                    Spacer()

                    HStack(spacing: 2) {
                        ForEach(ReadingFilterOption.allCases) { option in
                            let selected = filterOption == option
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    filterOption = option
                                }
                            } label: {
                                Text(option.label)
                                    .font(Theme.font(size: 11.5, weight: selected ? .medium : .regular))
                                    .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                    .padding(.horizontal, 10)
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

                    // Sort menu (Status / Quarter / Month)
                    Menu {
                        ForEach(ReadingSortOption.allCases) { option in
                            Button {
                                sortOption = option
                            } label: {
                                if sortOption == option {
                                    Label(option.label, systemImage: "checkmark")
                                } else {
                                    Text(option.label)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.secondaryInk)
                            Text(sortOption.label)
                                .font(Theme.font(size: 11.5, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                if filteredBooks.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "books.vertical")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(Theme.tertiaryInk)
                        Text(booksForYear.isEmpty ? "No books added for \(String(selectedYear)) yet" : "No \(filterOption.label.lowercased()) books")
                            .font(Theme.font(size: 14, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        if booksForYear.isEmpty {
                            Text("Add a book you're reading or planning to read, along with dates, genre, and notes.")
                                .font(Theme.font(size: 12.5))
                                .foregroundStyle(Theme.secondaryInk)
                            Button("Add your first book") {
                                showingAddBook = true
                            }
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 12.5, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .padding(.top, 4)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                } else if sortOption == .status {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredBooks.enumerated()), id: \.element.id) { index, book in
                            bookRow(book)
                            if index < filteredBooks.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 20) {
                        ForEach(groupedBookSections) { section in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(section.title)
                                        .font(Theme.font(size: 12.5, weight: .bold))
                                        .foregroundStyle(Theme.secondaryInk)
                                    Text("\(section.books.count)")
                                        .font(Theme.font(size: 11, weight: .medium))
                                        .foregroundStyle(Theme.tertiaryInk)
                                        .monospacedDigit()
                                    Spacer()
                                }
                                .padding(.bottom, 4)

                                Divider().opacity(0.35)

                                VStack(spacing: 0) {
                                    ForEach(Array(section.books.enumerated()), id: \.element.id) { index, book in
                                        bookRow(book)
                                        if index < section.books.count - 1 {
                                            Divider().opacity(0.4)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func bookRow(_ book: BookItem) -> some View {
        let isFinished = book.status == .finished
        let isHovered = hoveredBookId == book.id
        let statusTint: Color = {
            switch book.status {
            case .wantToRead: return Theme.color(for: .amber)
            case .reading: return Theme.color(for: .slate)
            case .finished: return Theme.accent
            }
        }()

        return HStack(alignment: .center, spacing: 14) {
            Button {
                withAnimation(.easeOut(duration: 0.14)) {
                    store.toggleBookFinished(book.id)
                }
            } label: {
                CheckCircle(isCompleted: isFinished, tint: Theme.accent, size: 17)
            }
            .buttonStyle(.plain)
            .help(isFinished ? "Mark as reading" : "Mark as finished")

            if let coverURL = store.bookCoverURL(for: book), let img = NSImage(contentsOf: coverURL) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 34, height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.75))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(book.title)
                        .font(Theme.font(size: 14.5, weight: .medium))
                        .foregroundStyle(isFinished ? Theme.tertiaryInk : Theme.ink)
                        .strikethrough(isFinished, color: Theme.tertiaryInk)
                        .lineLimit(1)

                    if !book.genre.isEmpty {
                        Text(book.genre.uppercased())
                            .font(Theme.font(size: 8.5, weight: .medium))
                            .tracking(0.6)
                            .foregroundStyle(statusTint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(statusTint.opacity(0.12)))
                    }
                }

                HStack(spacing: 12) {
                    if !book.author.isEmpty {
                        Text(book.author)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    if let dateSummary = dateRangeLabel(for: book) {
                        Text(dateSummary)
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(book.isOverdue ? Theme.color(for: .rose) : Theme.tertiaryInk)
                    }
                }
            }

            Spacer(minLength: 8)

            // Notes page button
            Button {
                withAnimation(.easeOut(duration: 0.16)) {
                    activeNotesBookId = book.id
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: book.hasNotes ? "note.text" : "square.and.pencil")
                        .font(.system(size: 10.5))
                    Text("Notes")
                        .font(Theme.font(size: 11.5, weight: .medium))
                }
                .foregroundStyle(book.hasNotes ? Theme.accent : Theme.secondaryInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(book.hasNotes ? Theme.accentSoft : Theme.subtleFill))
            }
            .buttonStyle(.plain)
            .help("Open notes for \(book.title)")

            HStack(spacing: 8) {
                Button {
                    editingBook = book
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
                .help("Edit book")

                Button {
                    store.deleteBook(book.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
                .help("Delete book")
            }
            .opacity(isHovered ? 1 : 0)
            .animation(.easeOut(duration: 0.14), value: isHovered)
            .frame(width: 40, alignment: .trailing)
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredBookId = inside ? book.id : (hoveredBookId == book.id ? nil : hoveredBookId)
        }
    }

    private func dateRangeLabel(for book: BookItem) -> String? {
        if book.status == .finished, let done = book.finishedDate {
            return "Finished \(shortDate(done))"
        }
        switch (book.startDate, book.plannedEndDate) {
        case let (start?, end?):
            return "\(shortDate(start)) → \(shortDate(end))"
        case let (start?, nil):
            return "Started \(shortDate(start))"
        case let (nil, end?):
            return "Target \(shortDate(end))"
        case (nil, nil):
            return nil
        }
    }

    private func shortDate(_ key: DateKey) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: key.toDate())
    }
}

private struct BookNotesPage: View {
    @Bindable var store: PlannerStore
    let book: BookItem
    let onBack: () -> Void
    let onEdit: () -> Void

    private var notesBinding: Binding<String> {
        Binding(
            get: { store.bookNotes(for: book.id) },
            set: { store.setBookNotes($0, for: book.id) }
        )
    }

    private var wordCount: Int {
        store.bookNotes(for: book.id).split { $0.isWhitespace || $0.isNewline }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                // Back navigation
                HStack {
                    Button(action: onBack) {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Reading List")
                                .font(Theme.font(size: 12.5, weight: .medium))
                        }
                        .foregroundStyle(Theme.secondaryInk)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(action: onEdit) {
                        HStack(spacing: 5) {
                            Image(systemName: "pencil")
                                .font(.system(size: 11))
                            Text("Edit Details")
                                .font(Theme.font(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                // Book header
                HStack(alignment: .center, spacing: 18) {
                    if let coverURL = store.bookCoverURL(for: book), let img = NSImage(contentsOf: coverURL) {
                        Image(nsImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 64, height: 94)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(book.title)
                            .font(Theme.font(size: 30, weight: .bold))
                            .tracking(-0.6)
                            .foregroundStyle(Theme.ink)

                        HStack(spacing: 12) {
                            if !book.author.isEmpty {
                                Text(book.author)
                                    .font(Theme.font(size: 14))
                                    .foregroundStyle(Theme.secondaryInk)
                            }
                            if !book.genre.isEmpty {
                                Text(book.genre.uppercased())
                                    .font(Theme.font(size: 9.5, weight: .medium))
                                    .tracking(0.8)
                                    .foregroundStyle(Theme.accent)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Theme.accentSoft))
                            }
                        }
                    }
                }

                // Distraction-free notes card
                PlannerCard(padding: 28) {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Notes & Highlights", systemImage: "note.text")

                        ZStack(alignment: .topLeading) {
                            if store.bookNotes(for: book.id).isEmpty {
                                Text("Jot down takeaways, favorite quotes, chapter notes, or reflections…")
                                    .font(Theme.font(size: 14))
                                    .foregroundStyle(Theme.tertiaryInk)
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }

                            TextEditor(text: notesBinding)
                                .font(Theme.font(size: 14))
                                .lineSpacing(6.5)
                                .scrollContentBackground(.hidden)
                                .foregroundStyle(Theme.ink)
                                .frame(minHeight: 380)
                        }

                        if wordCount > 0 {
                            HStack {
                                Spacer()
                                Text("\(wordCount) \(wordCount == 1 ? "word" : "words")")
                                    .font(Theme.font(size: 11))
                                    .foregroundStyle(Theme.tertiaryInk)
                                    .monospacedDigit()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }
}

private struct BookEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingAddedOn: DateKey
    private let existingHasNotes: Bool
    private let existingCoverFilename: String?
    private let existingCoverURL: URL?
    private let existingFinishedDate: DateKey?
    private let existingCreatedAt: Date

    @State private var title: String
    @State private var author: String
    @State private var genre: String
    @State private var status: ReadingStatus
    @State private var hasStartDate: Bool
    @State private var startDate: Date
    @State private var hasPlannedEndDate: Bool
    @State private var plannedEndDate: Date
    @State private var pickedCoverURL: URL? = nil
    @State private var removeExistingCover = false

    let onSave: (BookItem, URL?, Bool) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        book: BookItem?,
        existingCoverURL: URL? = nil,
        defaultYear: Int,
        onSave: @escaping (BookItem, URL?, Bool) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (book == nil)
        self.existingId = book?.id
        let fallbackAdded = DateKey(date: Date())
        self.existingAddedOn = book?.addedOn ?? fallbackAdded
        self.existingHasNotes = book?.hasNotes ?? false
        self.existingCoverFilename = book?.coverFilename
        self.existingCoverURL = existingCoverURL
        self.existingFinishedDate = book?.finishedDate
        self.existingCreatedAt = book?.createdAt ?? Date()

        self._title = State(initialValue: book?.title ?? "")
        self._author = State(initialValue: book?.author ?? "")
        self._genre = State(initialValue: book?.genre ?? "Non-Fiction")
        self._status = State(initialValue: book?.status ?? .wantToRead)

        self._hasStartDate = State(initialValue: book?.startDate != nil)
        self._startDate = State(initialValue: book?.startDate?.toDate() ?? Date())

        self._hasPlannedEndDate = State(initialValue: book?.plannedEndDate != nil)
        let defaultEnd = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
        self._plannedEndDate = State(initialValue: book?.plannedEndDate?.toDate() ?? defaultEnd)

        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var previewCoverURL: URL? {
        if let pickedCoverURL { return pickedCoverURL }
        if removeExistingCover { return nil }
        return existingCoverURL
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add Book" : "Edit Book")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            // Optional cover picture picker
            HStack(spacing: 14) {
                Button(action: chooseCoverImage) {
                    ZStack {
                        if let url = previewCoverURL, let img = NSImage(contentsOf: url) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 54, height: 78)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        } else {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Theme.subtleFill)
                                .frame(width: 54, height: 78)
                                .overlay(
                                    Image(systemName: "photo")
                                        .font(.system(size: 18, weight: .light))
                                        .foregroundStyle(Theme.tertiaryInk)
                                )
                        }
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Theme.hairline, lineWidth: 1)
                            .frame(width: 54, height: 78)
                    }
                }
                .buttonStyle(.plain)
                .help("Choose cover picture")

                VStack(alignment: .leading, spacing: 5) {
                    Text("Cover Picture (optional)")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    HStack(spacing: 12) {
                        Button(previewCoverURL == nil ? "Choose Cover…" : "Change Cover…", action: chooseCoverImage)
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 12, weight: .medium))
                            .foregroundStyle(Theme.accent)
                        if previewCoverURL != nil {
                            Button("Remove") {
                                pickedCoverURL = nil
                                removeExistingCover = true
                            }
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.tertiaryInk)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Book Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Meditations, Atomic Habits", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Author")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Marcus Aurelius", text: $author)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Genre")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 8) {
                    TextField("Genre", text: $genre)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))

                    Menu {
                        ForEach(BookItem.defaultGenres, id: \.self) { option in
                            Button(option) { genre = option }
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                            .frame(width: 32, height: 32)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Status")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                Picker("Status", selection: $status) {
                    ForEach(ReadingStatus.allCases) { item in
                        Text(item.label).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Start date", isOn: $hasStartDate)
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    if hasStartDate {
                        DatePicker("", selection: $startDate, displayedComponents: .date)
                            .labelsHidden()
                            .datePickerStyle(.compact)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Planned end date", isOn: $hasPlannedEndDate)
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    if hasPlannedEndDate {
                        DatePicker("", selection: $plannedEndDate, displayedComponents: .date)
                            .labelsHidden()
                            .datePickerStyle(.compact)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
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

                Button(isNew ? "Add Book" : "Save") {
                    let book = BookItem(
                        id: existingId ?? UUID(),
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        author: author.trimmingCharacters(in: .whitespacesAndNewlines),
                        genre: genre.trimmingCharacters(in: .whitespacesAndNewlines),
                        status: status,
                        startDate: hasStartDate ? DateKey(date: startDate) : nil,
                        plannedEndDate: hasPlannedEndDate ? DateKey(date: plannedEndDate) : nil,
                        finishedDate: status == .finished ? (existingFinishedDate ?? .today()) : nil,
                        addedOn: existingAddedOn,
                        hasNotes: existingHasNotes,
                        coverFilename: removeExistingCover ? nil : existingCoverFilename,
                        createdAt: existingCreatedAt
                    )
                    onSave(book, pickedCoverURL, removeExistingCover && pickedCoverURL == nil)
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
