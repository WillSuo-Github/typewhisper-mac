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

/// Single unified Studio Gallery offering all six crafted floating capsule styles.
struct IndicatorStylePicker: View {
    @AppStorage(UserDefaultsKeys.capsuleWaveformStyle) private var waveformStyle: CapsuleWaveformStyle = .codex
    @ObservedObject private var dictation = DictationViewModel.shared
    @Environment(\.colorScheme) private var colorScheme

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(CapsuleWaveformStyle.allCases) { style in
                IndicatorOptionTile(
                    label: style.displayName,
                    subtitle: style.subtitle,
                    isSelected: waveformStyle == style,
                    action: {
                        if dictation.indicatorStyle != .minimal {
                            dictation.indicatorStyle = .minimal
                        }
                        if dictation.notchIndicatorRightContent != .waveform {
                            dictation.notchIndicatorRightContent = .waveform
                        }
                        if waveformStyle != style {
                            waveformStyle = style
                        }
                    }
                ) {
                    thumbnail(for: style)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            if dictation.indicatorStyle != .minimal {
                dictation.indicatorStyle = .minimal
            }
        }
    }

    @ViewBuilder
    private func thumbnail(for style: CapsuleWaveformStyle) -> some View {
        switch style {
        case .codex:
            HStack {
                CodexWaveView.thumbnail
            }
            .padding(.horizontal, 12)
            .frame(width: 72, height: 28)
            .background(.black, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.65)
            )
        case .siri27:
            SiriWaveView(source: .preview())
                .frame(width: 64, height: 24)
                .padding(.horizontal, 5)
                .frame(width: 76, height: 28)
                .background(.black.opacity(0.90), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.65)
                )
        case .prism:
            PrismCapsuleView.thumbnail(theme: dictation.indicatorTheme, colorScheme: colorScheme)
        case .braun:
            BraunVUCapsuleView.thumbnail(theme: dictation.indicatorTheme)
        case .silk:
            SilkCapsuleView.thumbnail(theme: dictation.indicatorTheme, colorScheme: colorScheme)
        case .halo:
            HaloCapsuleView.thumbnail(theme: dictation.indicatorTheme, colorScheme: colorScheme)
        }
    }
}
