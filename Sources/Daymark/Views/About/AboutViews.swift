import AppKit
import SwiftUI

struct AboutView: View {
    @Environment(\.openWindow) private var openWindow

    private var versionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.2027"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 78, height: 78)

            VStack(spacing: 4) {
                Text("Daymark")
                    .font(Theme.font(size: 21, weight: .bold))
                    .tracking(-0.3)
                    .foregroundStyle(Theme.ink)

                Text(versionString)
                    .font(Theme.font(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
            }

            VStack(spacing: 5) {
                Text("© Aditya Khullar 2027.")
                    .font(Theme.font(size: 11.5))
                    .foregroundStyle(Theme.secondaryInk)

                HStack(spacing: 0) {
                    Text("Use of this software is subject to the ")
                        .font(Theme.font(size: 11))
                        .foregroundStyle(Theme.tertiaryInk)

                    Button {
                        openWindow(id: "eula")
                        NSApplication.shared.activate(ignoringOtherApps: true)
                    } label: {
                        Text("End User License Agreement")
                            .font(Theme.font(size: 11, weight: .medium))
                            .underline()
                            .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                    .onHover { inside in
                        if inside {
                            NSCursor.pointingHand.push()
                        } else {
                            NSCursor.pop()
                        }
                    }

                    Text(".")
                        .font(Theme.font(size: 11))
                        .foregroundStyle(Theme.tertiaryInk)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.top, 2)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 26)
        .frame(width: 450)
        .background(Theme.surface)
    }
}

struct EULAWindowView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Header bar
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("End User License Agreement")
                        .font(Theme.font(size: 17, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(Theme.ink)
                    Text("Version 1.0 — 2027")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                }
                Spacer()
                Button("Close") {
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.accent))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(Theme.sidebar)

            Divider().opacity(0.6)

            // Non-editable, selectable scrollable text view
            ReadOnlyTextView(text: EULA.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.canvas)
        }
        .frame(minWidth: 560, idealWidth: 660, minHeight: 460, idealHeight: 580)
        .background(Theme.canvas)
    }
}

/// Native AppKit non-editable, selectable, scrollable text view styled with Gotham.
struct ReadOnlyTextView: NSViewRepresentable {
    let text: String
    var inset: NSSize = NSSize(width: 24, height: 22)

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false

        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.drawsBackground = false
        textView.textContainerInset = inset
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4.5
        paragraph.paragraphSpacing = 6

        let font = NSFont(name: "Gotham-Book", size: 12.5) ?? NSFont.systemFont(ofSize: 12.5)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph
        ]
        textView.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: attributes))

        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        if let textView = nsView.documentView as? NSTextView {
            textView.textColor = .labelColor
        }
    }
}
