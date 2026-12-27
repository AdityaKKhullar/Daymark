import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct JournalSectionView: View {
    @Bindable var store: PlannerStore
    @State private var selectedPhoto: JournalPhoto? = nil
    @State private var hoveredPhotoId: UUID? = nil
    @State private var isDropTargeted = false

    private var dateKey: DateKey { store.selectedDate }
    private var photos: [JournalPhoto] { store.journalPhotos(on: dateKey) }

    private var journalBinding: Binding<String> {
        Binding(
            get: { store.journalText(for: dateKey) },
            set: { store.setJournalText($0, for: dateKey) }
        )
    }

    private var wordCount: Int {
        let text = store.journalText(for: dateKey)
        return text.split { $0.isWhitespace || $0.isNewline }.count
    }

    var body: some View {
        PlannerCard(padding: 24) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    SectionHeader(
                        title: "Log & Journal",
                        systemImage: "square.and.pencil"
                    )

                    Button {
                        pickPhotos()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 10.5))
                            Text("Photo")
                                .font(Theme.font(size: 11, weight: .medium))
                        }
                        .foregroundStyle(Theme.secondaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Theme.subtleFill))
                    }
                    .buttonStyle(.plain)
                    .help("Attach a photo to this day's journal")

                    Button {
                        store.insertTimestampInJournal(for: dateKey)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.system(size: 10))
                            Text("Timestamp")
                                .font(Theme.font(size: 11, weight: .medium))
                        }
                        .foregroundStyle(Theme.secondaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Theme.subtleFill))
                    }
                    .buttonStyle(.plain)
                    .help("Insert current time (⌘⇧T)")
                }

                ZStack(alignment: .topLeading) {
                    if store.journalText(for: dateKey).isEmpty {
                        Text("Capture thoughts, decisions, wins, or quick notes…")
                            .font(Theme.font(size: 13.5))
                            .foregroundStyle(Theme.tertiaryInk)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: journalBinding)
                        .font(Theme.font(size: 14))
                        .lineSpacing(6.5)
                        .scrollContentBackground(.hidden)
                        .foregroundStyle(Theme.ink)
                        .frame(minHeight: photos.isEmpty ? 280 : 210)
                }

                if !photos.isEmpty {
                    Divider().opacity(0.4)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(photos) { photo in
                                photoThumbnail(photo)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                if (store.config.uiPreferences.showJournalWordCount && wordCount > 0) || !photos.isEmpty {
                    HStack {
                        if !photos.isEmpty {
                            Text("\(photos.count) \(photos.count == 1 ? "photo" : "photos")")
                                .font(Theme.font(size: 10.5))
                                .foregroundStyle(Theme.tertiaryInk)
                                .monospacedDigit()
                        }
                        Spacer()
                        if store.config.uiPreferences.showJournalWordCount && wordCount > 0 {
                            Text("\(wordCount) \(wordCount == 1 ? "word" : "words")")
                                .font(Theme.font(size: 10.5))
                                .foregroundStyle(Theme.tertiaryInk)
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    Theme.accent,
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                )
                .opacity(isDropTargeted ? 0.85 : 0)
                .animation(.easeOut(duration: 0.14), value: isDropTargeted)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop(providers:))
        .sheet(item: $selectedPhoto) { photo in
            JournalPhotoSheet(
                photo: photo,
                imageURL: store.photoURL(for: photo, on: dateKey),
                dateLabel: dateKey.formattedLong()
            ) { updatedCaption in
                store.updateJournalPhotoCaption(photo.id, caption: updatedCaption, on: dateKey)
            } onDelete: {
                store.deleteJournalPhoto(photo.id, on: dateKey)
            }
        }
    }

    @ViewBuilder
    private func photoThumbnail(_ photo: JournalPhoto) -> some View {
        let url = store.photoURL(for: photo, on: dateKey)
        let isHovered = hoveredPhotoId == photo.id

        ZStack(alignment: .topTrailing) {
            Button {
                selectedPhoto = photo
            } label: {
                Group {
                    if let nsImage = NSImage(contentsOf: url) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            Theme.subtleFill
                            Image(systemName: "photo")
                                .font(.system(size: 18))
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                    }
                }
                .frame(width: 112, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .help(photo.caption.isEmpty ? "Open photo" : photo.caption)

            if isHovered {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        store.deleteJournalPhoto(photo.id, on: dateKey)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(Color.black.opacity(0.65)))
                }
                .buttonStyle(.plain)
                .padding(5)
                .help("Remove photo")
            }
        }
        .onHover { inside in
            hoveredPhotoId = inside ? photo.id : (hoveredPhotoId == photo.id ? nil : hoveredPhotoId)
        }
    }

    private func pickPhotos() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        panel.prompt = "Attach"
        panel.message = "Choose one or more photos to add to this day's journal."
        if panel.runModal() == .OK {
            store.addJournalPhotos(from: panel.urls, on: dateKey)
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let direct = item as? URL {
                    url = direct
                } else {
                    url = nil
                }
                guard let url,
                      let type = UTType(filenameExtension: url.pathExtension),
                      type.conforms(to: .image) else { return }

                Task { @MainActor in
                    store.addJournalPhotos(from: [url], on: dateKey)
                }
            }
        }
        return accepted
    }
}

private struct JournalPhotoSheet: View {
    @Environment(\.dismiss) private var dismiss
    let photo: JournalPhoto
    let imageURL: URL
    let dateLabel: String
    let onSaveCaption: (String) -> Void
    let onDelete: () -> Void

    @State private var captionDraft: String

    init(
        photo: JournalPhoto,
        imageURL: URL,
        dateLabel: String,
        onSaveCaption: @escaping (String) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.photo = photo
        self.imageURL = imageURL
        self.dateLabel = dateLabel
        self.onSaveCaption = onSaveCaption
        self.onDelete = onDelete
        self._captionDraft = State(initialValue: photo.caption)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Journal Photo")
                        .font(Theme.font(size: 16, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(dateLabel)
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.secondaryInk)
                }
                Spacer()
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([imageURL])
                } label: {
                    Text("Show in Finder")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }

            Group {
                if let nsImage = NSImage(contentsOf: imageURL) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .scaledToFit()
                } else {
                    ZStack {
                        Theme.subtleFill
                        VStack(spacing: 6) {
                            Image(systemName: "photo")
                                .font(.system(size: 26))
                                .foregroundStyle(Theme.tertiaryInk)
                            Text("Image unavailable")
                                .font(Theme.font(size: 12.5))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }
                    .frame(height: 220)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: 420)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            TextField("Add a caption…", text: $captionDraft)
                .textFieldStyle(.plain)
                .font(Theme.font(size: 13))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                .onSubmit {
                    onSaveCaption(captionDraft)
                    dismiss()
                }

            HStack {
                Button("Remove", role: .destructive) {
                    onDelete()
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5))
                .foregroundStyle(.red)

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5))
                .foregroundStyle(Theme.secondaryInk)

                Button("Save") {
                    onSaveCaption(captionDraft)
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.accent))
            }
        }
        .padding(22)
        .frame(width: 560)
        .background(Theme.surface)
    }
}
