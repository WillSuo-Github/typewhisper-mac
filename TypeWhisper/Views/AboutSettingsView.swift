import SwiftUI

struct AboutSettingsView: View {
    @ObservedObject private var license = LicenseService.shared
    @ObservedObject private var updateCoordinator = ServiceContainer.shared.managedUpdateCoordinator
    @State private var isLogoHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Form {
            Section {
                VStack(spacing: 14) {
                    WaveformLogoView(isActive: isLogoHovering && !reduceMotion)
                        .frame(width: 108, height: 44)
                        .scaleEffect(isLogoHovering && !reduceMotion ? 1.04 : 1.0)
                        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: isLogoHovering)
                        .onHover { isLogoHovering = $0 }
                        .accessibilityHidden(true)

                    VStack(spacing: 6) {
                        Text("TypeWhisper")
                            .font(.title2.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)

                        if license.isSupporter, let tier = license.supporterTier {
                            SupporterBadgeView(tier: tier)
                        }

                        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
                        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
                        let channelSuffix = AppConstants.releaseChannel.versionDisplayName.map { " · \($0)" } ?? ""
                        StudioStatusPill(
                            text: "v\(version) (\(build))\(channelSuffix)",
                            style: .neutral,
                            showsIndicator: false
                        )

                        if let previewRelease = AppConstants.previewRelease {
                            Link(destination: previewRelease.url) {
                                Text("Release \(previewRelease.tag)")
                            }
                            .font(.caption)
                        }
                    }

                    Text(String(localized: "Fast, private speech-to-text for your Mac. Transcribe with local or cloud engines, process text with AI prompts, and insert directly into any app."))
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 440)

                    HStack(spacing: 10) {
                        if let coordinator = WhatsNewCoordinator.shared {
                            WhatsNewButton(coordinator: coordinator)
                        }

                        #if !APPSTORE
                        Button(String(localized: "Check for Updates...")) {
                            UpdateChecker.shared?.checkForUpdates()
                        }
                        .disabled(updateCoordinator.checkRefusal != nil || UpdateChecker.shared?.canCheckForUpdates() != true)
                        #endif

                        Button {
                            openSetupWizard()
                        } label: {
                            Label(
                                localizedAppText("Setup Wizard", de: "Einrichtungsassistent", zh: "设置向导"),
                                systemImage: "sparkles"
                            )
                        }
                    }
                    .controlSize(.regular)
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }

            Section {
                VStack(spacing: 4) {
                    Text(String(localized: "\u{00A9} 2024-2026 TypeWhisper Contributors"))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(String(localized: "Licensed under the GNU General Public License v3.0"))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 500, minHeight: 300)
    }

    private func openSetupWizard() {
        UserDefaults.standard.set(0, forKey: UserDefaultsKeys.setupWizardCurrentStep)
        NotificationCenter.default.post(name: .resetSetupWizardWindow, object: nil)
        ManagedAppWindowOpener.shared.open(id: "setup")
    }
}

private struct WhatsNewButton: View {
    @ObservedObject var coordinator: WhatsNewCoordinator

    var body: some View {
        Button("New in TypeWhisper") {
            NotificationCenter.default.post(name: .whatsNewRequested, object: nil)
        }
        .disabled(coordinator.operationInProgress)
    }
}

/// The same wave as the recording indicator, without opening the microphone.
struct WaveformLogoView: View {
    var isActive: Bool

    var body: some View {
        SiriWaveView(source: .preview(animated: isActive))
            .aspectRatio(2.5, contentMode: .fit)
            .padding(.horizontal, 6)
            .background(.black.opacity(0.88), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5)
            )
    }
}
