import SwiftUI
import TypeWhisperPluginSDK

#if DEBUG
struct ScreenshotIndicatorShowcaseView: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @StateObject private var countdownModel = CalendarMeetingCountdownModel()
    @State private var prepared = false

    var body: some View {
        HomeSettingsView()
            .overlay(alignment: .bottom) {
                OverlayIndicatorView(countdownModel: countdownModel)
                    .frame(width: 500, height: 200)
                    .padding(.bottom, 28)
                    .allowsHitTesting(false)
            }
            .onAppear {
                guard !prepared else { return }
                prepared = true
                dictation.prepareScreenshotIndicatorFixture()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    dictation.partialText = String(
                        localized: "Hello, this is a live preview of the streaming text..."
                    )
                }
                if AppConstants.screenshotState == "indicator-model-menu" {
                    dictation.notchIndicatorRightContent = .model
                    prepareModelMenuFixture()
                    // Opens the menu once the showcase and its indicator are on screen.
                    let timer = Timer(timeInterval: 1.5, repeats: false) { _ in
                        MainActor.assumeIsolated {
                            IndicatorModelMenuController.shared.showMenu()
                        }
                    }
                    RunLoop.main.add(timer, forMode: .common)
                }
            }
    }

    /// Engines in typical states: a downloaded local model in use, a cloud model chosen for
    /// the next dictation, a model that needs a download and an engine without an API key.
    private func prepareModelMenuFixture() {
        let parakeet = DictationQuickSelectionEngine(
            providerId: "parakeet",
            displayName: "Parakeet",
            isAuthAvailable: true,
            isConfigured: true,
            managesLocalModels: true,
            selectedModelId: "parakeet-tdt-0.6b-v3",
            restorableModelId: "parakeet-tdt-0.6b-v3",
            models: [
                PluginModelInfo(id: "parakeet-tdt-0.6b-v3", displayName: "Parakeet TDT v3", downloaded: true, loaded: true),
                PluginModelInfo(id: "parakeet-tdt-0.6b-v2", displayName: "Parakeet TDT v2 (English)", downloaded: true, loaded: false),
                PluginModelInfo(id: "parakeet-ultra", displayName: "Parakeet Ultra", downloaded: false, loaded: false),
            ]
        )
        let groq = DictationQuickSelectionEngine(
            providerId: "groq",
            displayName: "Groq",
            isAuthAvailable: true,
            isConfigured: true,
            managesLocalModels: false,
            selectedModelId: "whisper-large-v3-turbo",
            restorableModelId: nil,
            models: [
                PluginModelInfo(id: "whisper-large-v3-turbo", displayName: "Whisper Large v3 Turbo"),
                PluginModelInfo(id: "whisper-large-v3", displayName: "Whisper Large v3"),
            ]
        )
        let openAI = DictationQuickSelectionEngine(
            providerId: "openai",
            displayName: "OpenAI",
            isAuthAvailable: true,
            isConfigured: false,
            managesLocalModels: false,
            selectedModelId: nil,
            restorableModelId: nil,
            models: [PluginModelInfo(id: "gpt-4o-transcribe", displayName: "GPT-4o Transcribe")]
        )
        var snapshot = DictationQuickSelectionSnapshot()
        snapshot.isLocked = true
        snapshot.modelGroups = DictationQuickSelection.modelGroups(
            engines: [parakeet, groq, openAI],
            selectedProviderId: "parakeet"
        )
        snapshot.modelName = "Parakeet TDT v3"
        let next = DictationModelChoice(providerId: "groq", modelId: "whisper-large-v3-turbo")
        IndicatorModelMenuController.shared.prepareScreenshotFixture(
            snapshot: snapshot,
            pending: PendingDictationModelSwitch(
                choice: next,
                title: "Whisper Large v3 Turbo",
                baseline: DictationModelSelectionState(providerId: "parakeet", modelId: "parakeet-tdt-0.6b-v3")
            )
        )
    }
}
#endif

// MARK: - Option Tile

/// Selectable studio stage tile shared by the style, waveform, and theme pickers.
struct IndicatorOptionTile<Icon: View>: View {
    let label: String
    var subtitle: String? = nil
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let icon: () -> Icon
    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: colorScheme == .dark
                                    ? [Color(white: 0.14), Color(white: 0.08)]
                                    : [Color(red: 0.16, green: 0.18, blue: 0.23), Color(red: 0.10, green: 0.11, blue: 0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                        )

                    icon()
                }
                .frame(height: 52)
                .padding(.horizontal, 6)
                .padding(.top, 6)

                HStack(spacing: 5) {
                    Text(label)
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)

                    if let subtitle {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        isSelected
                            ? Color.accentColor.opacity(colorScheme == .dark ? 0.13 : 0.08)
                            : Color.primary.opacity(isHovered ? 0.055 : 0.03)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? Color.accentColor.opacity(0.85)
                            : Color.primary.opacity(isHovered ? 0.16 : 0.09),
                        lineWidth: isSelected ? 1.5 : 0.75
                    )
            )
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isSelected ? String(localized: "Selected") : "")
    }
}

// MARK: - Unified Indicator Style Picker

/// Single unified module combining indicator form factor (Codex, Siri27, Overlay, Notch)
/// so users pick their floating indicator style in one glance without stacked sub-pickers.
struct IndicatorStylePicker: View {
    @AppStorage(UserDefaultsKeys.capsuleWaveformStyle) private var waveformStyle: CapsuleWaveformStyle = .siri27
    @ObservedObject private var dictation = DictationViewModel.shared
    @Environment(\.colorScheme) private var systemColorScheme

    private let notchTileWidth: CGFloat = 86
    private let compactTileWidth: CGFloat = 76

    private var isCodexSelected: Bool {
        dictation.indicatorStyle == .minimal && waveformStyle == .codex
    }

    private var isSiriSelected: Bool {
        dictation.indicatorStyle == .minimal && waveformStyle == .siri27
    }

    var body: some View {
        HStack(spacing: 10) {
            IndicatorOptionTile(
                label: "Codex",
                isSelected: isCodexSelected,
                action: {
                    dictation.indicatorStyle = .minimal
                    waveformStyle = .codex
                    dictation.notchIndicatorRightContent = .waveform
                }
            ) {
                HStack {
                    CodexWaveView.thumbnail
                }
                .padding(.horizontal, 9)
                .frame(width: 64, height: 24)
                .background(.black, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                )
            }

            IndicatorOptionTile(
                label: "Siri27",
                isSelected: isSiriSelected,
                action: {
                    dictation.indicatorStyle = .minimal
                    waveformStyle = .siri27
                    dictation.notchIndicatorRightContent = .waveform
                }
            ) {
                SiriWaveView(source: .preview())
                    .frame(width: 54, height: 20)
                    .padding(.horizontal, 5)
                    .frame(width: 64, height: 24)
                    .background(.black.opacity(0.88), in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                    )
            }

            IndicatorOptionTile(
                label: String(localized: "Overlay"),
                isSelected: dictation.indicatorStyle == .overlay,
                action: { dictation.indicatorStyle = .overlay }
            ) {
                HStack(spacing: 4) {
                    tileStatusIndicator(size: 5, cornerRadius: 1.5)
                    tileContentLabel(dictation.notchIndicatorLeftContent, size: 7)
                    Spacer(minLength: 4)
                    tileContentLabel(dictation.notchIndicatorRightContent, size: 7)
                }
                .padding(.horizontal, 7)
                .frame(width: compactTileWidth, height: 22)
                .indicatorSurface(theme: dictation.indicatorTheme, shape: Capsule())
                .environment(\.colorScheme, dictation.indicatorTheme.preferredColorScheme ?? systemColorScheme)
            }

            IndicatorOptionTile(
                label: String(localized: "Notch"),
                isSelected: dictation.indicatorStyle == .notch,
                action: { dictation.indicatorStyle = .notch }
            ) {
                HStack(spacing: 0) {
                    HStack(spacing: 3) {
                        tileStatusIndicator(size: 7, cornerRadius: 2)
                        tileContentLabel(dictation.notchIndicatorLeftContent, size: 7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 6)

                    Color.clear.frame(width: 20)

                    tileContentLabel(dictation.notchIndicatorRightContent, size: 7)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.trailing, 6)
                }
                .frame(width: notchTileWidth, height: 22)
                .background(.black)
                .clipShape(NotchShape(bottomCornerRadius: 6))
                .environment(\.colorScheme, .dark)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tileStatusIndicator(size: CGFloat, cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(Color.primary.opacity(0.5))
            .frame(width: size, height: size)
    }

    @ViewBuilder
    private func tileContentLabel(_ content: NotchIndicatorContent, size: CGFloat) -> some View {
        switch content {
        case .indicator:
            Circle()
                .fill(Color.red)
                .frame(width: size * 0.7, height: size * 0.7)
        case .timer:
            Text("1:23")
                .font(.system(size: size, weight: .medium).monospacedDigit())
                .foregroundStyle(Color.primary.opacity(0.72))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        case .waveform:
            SiriWaveView(source: .preview())
                .frame(width: 18, height: 10)
        case .profile:
            Text("P")
                .font(.system(size: size * 0.9, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 3)
                .padding(.vertical, 1)
                .background(Color.primary.opacity(0.18), in: Capsule())
        case .model:
            HStack(spacing: 1) {
                Text("M")
                    .font(.system(size: size * 0.9, weight: .medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: size * 0.55, weight: .bold))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background(Color.primary.opacity(0.18), in: Capsule())
        case .none:
            Color.clear.frame(width: 0, height: 0)
        }
    }
}
