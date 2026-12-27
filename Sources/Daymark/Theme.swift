import AppKit
import CoreText
import SwiftUI

enum Theme {
    // Register bundled Gotham font family (idempotent per process)
    @MainActor
    private static var fontsRegistered = false

    @MainActor
    static func registerFonts() {
        guard !fontsRegistered else { return }
        fontsRegistered = true

        var candidateDirs: [URL] = []
        if let bundleFonts = Bundle.main.resourceURL?.appendingPathComponent("Fonts", isDirectory: true) {
            candidateDirs.append(bundleFonts)
        }
        // Fallback when running directly from the Swift package binary
        let executableDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        candidateDirs.append(executableDir.appendingPathComponent("Fonts", isDirectory: true))

        let fm = FileManager.default
        for dir in candidateDirs where fm.fileExists(atPath: dir.path) {
            guard let urls = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }
            for url in urls where url.pathExtension.lowercased() == "otf" {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
            break
        }
    }

    // Typography: Gotham family (using authentic weights)
    static func font(size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        let name: String
        switch weight {
        case .ultraLight:
            name = italic ? "Gotham-XLightItalic" : "Gotham-XLight"
        case .thin:
            name = italic ? "Gotham-ThinItalic" : "Gotham-Thin"
        case .light:
            name = italic ? "Gotham-LightItalic" : "Gotham-Light"
        case .medium, .semibold:
            name = italic ? "Gotham-MediumItalic" : "Gotham-Medium"
        case .bold:
            name = italic ? "Gotham-BoldItalic" : "Gotham-Bold"
        case .heavy:
            name = italic ? "Gotham-BlackItalic" : "Gotham-Black"
        case .black:
            name = italic ? "Gotham-UltraItalic" : "Gotham-Ultra"
        default:
            name = italic ? "Gotham-BookItalic" : "Gotham-Book"
        }
        return .custom(name, size: size)
    }

    // Apply macOS window & dynamic color appearance (System default = nil)
    @MainActor
    static func applyAppearance(mode: String) {
        switch mode {
        case "light":
            NSApp.appearance = NSAppearance(named: .aqua)
        case "dark":
            NSApp.appearance = NSAppearance(named: .darkAqua)
        default:
            NSApp.appearance = nil
        }
    }

    // Calm paper-planner adaptive palette (crisp warm light mode + deep dark mode)
    static let canvas = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.042, green: 0.044, blue: 0.049, alpha: 1.0)
            : NSColor(red: 0.976, green: 0.973, blue: 0.963, alpha: 1.0)
    })

    static let sidebar = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.058, green: 0.060, blue: 0.066, alpha: 1.0)
            : NSColor(red: 0.946, green: 0.942, blue: 0.930, alpha: 1.0)
    })

    static let surface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.082, green: 0.085, blue: 0.092, alpha: 1.0)
            : NSColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
    })

    static let subtleFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.048)
            : NSColor(white: 0.0, alpha: 0.035)
    })

    static let hairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.085)
            : NSColor(white: 0.0, alpha: 0.08)
    })

    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.36, green: 0.66, blue: 0.60, alpha: 1.0)
            : NSColor(red: 0.18, green: 0.42, blue: 0.38, alpha: 1.0)
    })

    static let accentSoft = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.36, green: 0.66, blue: 0.60, alpha: 0.16)
            : NSColor(red: 0.18, green: 0.42, blue: 0.38, alpha: 0.10)
    })

    static let ink = Color.primary
    static let secondaryInk = Color.secondary
    static let tertiaryInk = Color(nsColor: .tertiaryLabelColor)

    static func color(for tag: AccentTag) -> Color {
        switch tag {
        case .sage:
            return accent
        case .slate:
            return Color(nsColor: NSColor(name: nil) { a in
                a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    ? NSColor(red: 0.50, green: 0.64, blue: 0.80, alpha: 1.0)
                    : NSColor(red: 0.24, green: 0.38, blue: 0.54, alpha: 1.0)
            })
        case .amber:
            return Color(nsColor: NSColor(name: nil) { a in
                a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    ? NSColor(red: 0.86, green: 0.68, blue: 0.38, alpha: 1.0)
                    : NSColor(red: 0.68, green: 0.45, blue: 0.14, alpha: 1.0)
            })
        case .rose:
            return Color(nsColor: NSColor(name: nil) { a in
                a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    ? NSColor(red: 0.84, green: 0.52, blue: 0.54, alpha: 1.0)
                    : NSColor(red: 0.64, green: 0.27, blue: 0.30, alpha: 1.0)
            })
        case .plum:
            return Color(nsColor: NSColor(name: nil) { a in
                a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    ? NSColor(red: 0.70, green: 0.58, blue: 0.78, alpha: 1.0)
                    : NSColor(red: 0.44, green: 0.31, blue: 0.54, alpha: 1.0)
            })
        case .graphite:
            return Color(nsColor: NSColor(name: nil) { a in
                a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    ? NSColor(white: 0.65, alpha: 1.0)
                    : NSColor(white: 0.36, alpha: 1.0)
            })
        }
    }
}

struct PlannerCard<Content: View>: View {
    var padding: CGFloat = 22
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )
    }
}

struct SectionHeader: View {
    let title: String
    var systemImage: String? = nil
    var trailing: String? = nil
    var tint: Color = Theme.secondaryInk

    var body: some View {
        HStack(spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(Theme.font(size: 15.5, weight: .bold))
                .tracking(-0.2)
                .foregroundStyle(Theme.ink)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.tertiaryInk)
                    .monospacedDigit()
            }
        }
    }
}

struct PrimaryButtonLabel: View {
    let title: String
    var systemImage: String? = nil
    var isEnabled: Bool = true
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: compact ? 10 : 11, weight: .semibold))
            }
            Text(title)
                .font(Theme.font(size: compact ? 11.5 : 12.5, weight: .medium))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, compact ? 12 : 15)
        .padding(.vertical, compact ? 6.5 : 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isEnabled ? Theme.accent : Theme.tertiaryInk.opacity(0.35))
        )
    }
}

struct CheckCircle: View {
    let isCompleted: Bool
    var tint: Color = Theme.accent
    var size: CGFloat = 16

    var body: some View {
        ZStack {
            Circle()
                .fill(isCompleted ? tint : Color.clear)
                .frame(width: size, height: size)
            Circle()
                .strokeBorder(isCompleted ? tint : Theme.tertiaryInk.opacity(0.65), lineWidth: 1.4)
                .frame(width: size, height: size)
            if isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.54, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .contentShape(Rectangle())
    }
}

struct HairlineProgressBar: View {
    let value: Double
    var tint: Color = Theme.accent
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.hairline)
                    .frame(height: height)
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, value)) * geo.size.width, height: height)
                    .animation(.easeOut(duration: 0.25), value: value)
            }
        }
        .frame(height: height)
    }
}
