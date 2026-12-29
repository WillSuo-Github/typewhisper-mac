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

// MARK: - Capsule Waveform Visual Picker

struct CapsuleWaveformStylePicker: View {
    @Binding var selection: CapsuleWaveformStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localizedAppText("Waveform Style", de: "Wellenformstil", zh: "波形样式"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                IndicatorOptionTile(
                    label: "Codex",
                    subtitle: localizedAppText("6-bar minimal", de: "6 Balken", zh: "极简音柱"),
                    isSelected: selection == .codex,
                    action: { selection = .codex }
                ) {
                    HStack {
                        CodexWaveView.thumbnail
                    }
                    .padding(.horizontal, 10)
                    .frame(width: 68, height: 26)
                    .background(.black, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                    )
                }

                IndicatorOptionTile(
                    label: "Siri27",
                    subtitle: localizedAppText("Metal spectrum", de: "Metal-Spektrum", zh: "流体光谱"),
                    isSelected: selection == .siri27,
                    action: { selection = .siri27 }
                ) {
                    SiriWaveView(source: .preview())
                        .frame(width: 58, height: 22)
                        .padding(.horizontal, 6)
                        .frame(width: 68, height: 26)
                        .background(.black.opacity(0.88), in: Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                        )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Theme Tile Picker

struct IndicatorThemePicker: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @Environment(\.colorScheme) private var systemColorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "Theme"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach(IndicatorTheme.allCases, id: \.self) { theme in
                    IndicatorOptionTile(
                        label: theme.title,
                        isSelected: dictation.indicatorTheme == theme,
                        action: { dictation.indicatorTheme = theme }
                    ) {
                        themeSwatch(theme)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func themeSwatch(_ theme: IndicatorTheme) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(Color.primary.opacity(0.5))
                .frame(width: 5, height: 5)
            Text("1:23")
                .font(.system(size: 8, weight: .medium).monospacedDigit())
                .foregroundStyle(Color.primary.opacity(0.75))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 10)
        .frame(width: 62, height: 22)
        .indicatorSurface(theme: theme, shape: Capsule())
        .environment(\.colorScheme, theme.preferredColorScheme ?? systemColorScheme)
    }
}

// MARK: - Style Tile Picker

struct IndicatorStylePicker: View {
    @AppStorage(UserDefaultsKeys.capsuleWaveformStyle) private var waveformStyle: CapsuleWaveformStyle = .siri27
    @ObservedObject private var dictation = DictationViewModel.shared
    private let notchTileWidth: CGFloat = 92
    private let compactTileWidth: CGFloat = 76

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localizedAppText("Style", de: "Stil", zh: "指示器形态"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                styleTile(.notch, label: String(localized: "Notch")) {
                    HStack(spacing: 0) {
                        HStack(spacing: 3) {
                            tileStatusIndicator(size: 7, cornerRadius: 2)
                            tileContentLabel(dictation.notchIndicatorLeftContent, size: 7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 6)

                        Color.clear.frame(width: 24)

                        tileContentLabel(dictation.notchIndicatorRightContent, size: 7)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.trailing, 6)
                    }
                    .frame(width: notchTileWidth, height: 22)
                    .background(.black)
                    .clipShape(NotchShape(bottomCornerRadius: 6))
                }

                styleTile(.overlay, label: String(localized: "Overlay")) {
                    HStack(spacing: 4) {
                        tileStatusIndicator(size: 5, cornerRadius: 1.5)
                        tileContentLabel(dictation.notchIndicatorLeftContent, size: 7)
                        Spacer(minLength: 4)
                        tileContentLabel(dictation.notchIndicatorRightContent, size: 7)
                    }
                    .padding(.horizontal, 7)
                    .frame(width: compactTileWidth, height: 22)
                    .background(.black.opacity(0.88), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                    )
                }

                styleTile(.minimal, label: localizedAppText("Capsule", de: "Kapsel", zh: "极简胶囊")) {
                    HStack(spacing: 4) {
                        if dictation.notchIndicatorRightContent == .waveform {
                            if waveformStyle == .codex {
                                CodexWaveView.thumbnail
                            } else {
                                SiriWaveView(source: .preview())
                                    .frame(width: 46, height: 18)
                            }
                        } else {
                            tileStatusIndicator(size: 7, cornerRadius: 2)
                            if dictation.notchIndicatorRightContent != .none {
                                tileContentLabel(dictation.notchIndicatorRightContent, size: 7)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .frame(width: 60, height: 24)
                    .background(.black.opacity(0.9), in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func styleTile<Content: View>(
        _ style: IndicatorStyle,
        label: String,
        @ViewBuilder icon: @escaping () -> Content
    ) -> some View {
        IndicatorOptionTile(
            label: label,
            isSelected: dictation.indicatorStyle == style,
            action: { dictation.indicatorStyle = style },
            icon: icon
        )
    }

    private func tileStatusIndicator(size: CGFloat, cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(.white.opacity(0.45))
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
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        case .waveform:
            SiriWaveView(source: .preview())
                .frame(width: 18, height: 10)
        case .profile:
            Text("P")
                .font(.system(size: size * 0.9, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 3)
                .padding(.vertical, 1)
                .background(.white.opacity(0.2), in: Capsule())
        case .model:
            HStack(spacing: 1) {
                Text("M")
                    .font(.system(size: size * 0.9, weight: .medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: size * 0.55, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background(.white.opacity(0.2), in: Capsule())
        case .none:
            Color.clear.frame(width: 0, height: 0)
        }
    }
}
