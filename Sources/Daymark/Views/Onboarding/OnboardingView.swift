import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct OnboardingView: View {
    @Bindable var store: PlannerStore

    @State private var step: Int = 0 // 0 = EULA, 1 = Profile
    @State private var acceptedEULA: Bool = false
    @State private var name: String = ""
    @State private var chosenAvatarURL: URL? = nil

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            VStack(spacing: 28) {
                // Minimal brand header + step indicator
                VStack(spacing: 16) {
                    HStack(spacing: 9) {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Theme.accent)
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle()
                                    .fill(.white.opacity(0.92))
                                    .frame(width: 8, height: 8)
                            )
                        Text("Daymark")
                            .font(Theme.font(size: 16, weight: .bold))
                            .tracking(-0.2)
                            .foregroundStyle(Theme.ink)
                    }

                    HStack(spacing: 8) {
                        stepPill(index: 0, label: "License")
                        stepDivider
                        stepPill(index: 1, label: "Profile")
                    }
                }

                // Step content card
                PlannerCard(padding: 32) {
                    Group {
                        if step == 0 {
                            eulaStep
                        } else {
                            profileStep
                        }
                    }
                }
                .frame(maxWidth: step == 0 ? 660 : 500)
                .animation(.easeOut(duration: 0.2), value: step)
            }
            .padding(36)
        }
        .font(Theme.font(size: 13))
        .frame(minWidth: 940, minHeight: 620)
    }

    private func stepPill(index: Int, label: String) -> some View {
        let isActive = step == index
        let isComplete = step > index
        return HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(isActive || isComplete ? Theme.accent : Theme.subtleFill)
                    .frame(width: 18, height: 18)
                if isComplete {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                } else {
                    Text("\(index + 1)")
                        .font(Theme.font(size: 10, weight: .medium))
                        .foregroundStyle(isActive ? .white : Theme.tertiaryInk)
                }
            }
            Text(label)
                .font(Theme.font(size: 11.5, weight: isActive ? .medium : .regular))
                .foregroundStyle(isActive ? Theme.ink : Theme.tertiaryInk)
        }
    }

    private var stepDivider: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(width: 24, height: 1)
    }

    // MARK: - Step 1: EULA Acceptance

    private var eulaStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("End User License Agreement")
                    .font(Theme.font(size: 22, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(Theme.ink)
                Text("Please read and accept the license terms before using Daymark.")
                    .font(Theme.font(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
            }

            ReadOnlyTextView(text: EULA.text, inset: NSSize(width: 18, height: 16))
                .frame(height: 290)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.canvas))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))

            Button {
                acceptedEULA.toggle()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: acceptedEULA ? "checkmark.square.fill" : "square")
                        .font(.system(size: 16))
                        .foregroundStyle(acceptedEULA ? Theme.accent : Theme.tertiaryInk)
                    Text("I have read and agree to the End User License Agreement.")
                        .font(Theme.font(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack {
                Spacer()

                Button {
                    withAnimation(.easeOut(duration: 0.18)) { step = 1 }
                } label: {
                    Text("Accept & Continue")
                        .font(Theme.font(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(acceptedEULA ? Theme.accent : Theme.tertiaryInk.opacity(0.35))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!acceptedEULA)
            }
        }
    }

    // MARK: - Step 3: Offline Profile Setup

    private var profileStep: some View {
        let canFinish = !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Set Up Your Profile")
                    .font(Theme.font(size: 24, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(Theme.ink)
                Text("Personalize your local workspace with your name and an optional photo.")
                    .font(Theme.font(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
            }

            // Optional Profile Photo
            HStack(spacing: 18) {
                Button(action: pickAvatar) {
                    ZStack {
                        if let url = chosenAvatarURL, let img = NSImage(contentsOf: url) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 72, height: 72)
                                .clipShape(Circle())
                        } else {
                            Circle()
                                .fill(Theme.subtleFill)
                                .frame(width: 72, height: 72)
                                .overlay(
                                    Image(systemName: "person.fill")
                                        .font(.system(size: 26, weight: .light))
                                        .foregroundStyle(Theme.tertiaryInk)
                                )
                        }
                        Circle()
                            .strokeBorder(Theme.hairline, lineWidth: 1)
                            .frame(width: 72, height: 72)
                    }
                }
                .buttonStyle(.plain)
                .help("Choose profile photo")

                VStack(alignment: .leading, spacing: 6) {
                    Text("Profile Photo (optional)")
                        .font(Theme.font(size: 13, weight: .medium))
                        .foregroundStyle(Theme.ink)

                    HStack(spacing: 12) {
                        Button(chosenAvatarURL == nil ? "Choose Photo…" : "Change Photo…", action: pickAvatar)
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 12, weight: .medium))
                            .foregroundStyle(Theme.accent)

                        if chosenAvatarURL != nil {
                            Button("Remove") { chosenAvatarURL = nil }
                                .buttonStyle(.plain)
                                .font(Theme.font(size: 12))
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                    }
                }
            }

            // Name field
            VStack(alignment: .leading, spacing: 6) {
                Text("Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Your name", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 14))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill))
                    .onSubmit {
                        if canFinish { finishSetup() }
                    }
            }

            // Exact requested offline disclaimer
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.top, 2)
                Text("This profile is completely offline. To prevent loss of data, create a backup from the settings later.")
                    .font(Theme.font(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
                    .lineSpacing(3)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill))

            HStack {
                Button {
                    withAnimation(.easeOut(duration: 0.18)) { step = 0 }
                } label: {
                    Text("Back")
                        .font(Theme.font(size: 13))
                        .foregroundStyle(Theme.secondaryInk)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: finishSetup) {
                    Text("Get Started")
                        .font(Theme.font(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(canFinish ? Theme.accent : Theme.tertiaryInk.opacity(0.35))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canFinish)
            }
        }
    }

    private func pickAvatar() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        panel.prompt = "Select Photo"
        if panel.runModal() == .OK, let url = panel.url {
            chosenAvatarURL = url
        }
    }

    private func finishSetup() {
        store.completeOnboarding(
            name: name,
            countryCode: store.profile.countryCode,
            countryName: store.profile.countryName,
            avatarSourceURL: chosenAvatarURL
        )
    }
}
