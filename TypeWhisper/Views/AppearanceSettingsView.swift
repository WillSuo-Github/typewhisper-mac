import SwiftUI
import TypeWhisperPluginSDK

/// Menu bar and Dock presence plus the dictation indicator. Users can opt in
/// to a live on-screen preview from the toolbar without colliding with real
/// dictation sessions.
struct AppearanceSettingsView: View {
    private enum AppVisibilityMode: String, CaseIterable {
        case menuBar
        case dock
        case dockWhileWindowOpen
    }

    @AppStorage(UserDefaultsKeys.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(UserDefaultsKeys.dockIconBehaviorWhenMenuBarHidden) private var dockIconBehaviorRawValue = DockIconBehavior.keepVisible.rawValue
    @ObservedObject private var pluginManager = PluginManager.shared
    @ObservedObject private var dictation = DictationViewModel.shared
    @ObservedObject private var recorder = AudioRecorderViewModel.shared
    @ObservedObject private var previewSession = IndicatorPreviewSession.shared

    private var supportsTranscriptPreview: Bool {
        dictation.indicatorStyle.supportsTranscriptPreview
    }

    private var supportsPositionSelection: Bool {
        dictation.indicatorStyle == .overlay || dictation.indicatorStyle == .minimal
    }

    private var previewEngineOptions: [TranscriptionEnginePlugin] {
        pluginManager.transcriptionEngines
    }

    private var dockIconBehavior: DockIconBehavior {
        get { DockIconBehavior(rawValue: dockIconBehaviorRawValue) ?? .keepVisible }
        nonmutating set { dockIconBehaviorRawValue = newValue.rawValue }
    }

    private var appVisibilityMode: AppVisibilityMode {
        get {
            if showMenuBarIcon {
                return .menuBar
            }

            return dockIconBehavior == .keepVisible ? .dock : .dockWhileWindowOpen
        }
        nonmutating set {
            switch newValue {
            case .menuBar:
                showMenuBarIcon = true
                dockIconBehavior = .keepVisible
            case .dock:
                showMenuBarIcon = false
                dockIconBehavior = .keepVisible
            case .dockWhileWindowOpen:
                showMenuBarIcon = false
                dockIconBehavior = .onlyWhileWindowOpen
            }
        }
    }

    private var appVisibilityDescription: LocalizedStringKey {
        switch appVisibilityMode {
        case .menuBar:
            "TypeWhisper stays in the menu bar and hides its Dock icon while no window is open."
        case .dock:
            "TypeWhisper stays accessible via the Dock icon."
        case .dockWhileWindowOpen:
            "TypeWhisper hides both icons until a window opens. To reopen Settings later, launch TypeWhisper from Spotlight or the Applications folder."
        }
    }

    private var indicatorTranscriptPreviewSliderValue: Binding<Double> {
        Binding(
            get: { Double(dictation.indicatorTranscriptPreviewFontSizeOffset) },
            set: { dictation.indicatorTranscriptPreviewFontSizeOffset = Int($0.rounded()) }
        )
    }

    private var indicatorTranscriptPreviewSizeLabel: String {
        "\(Int(dictation.indicatorTranscriptPreviewFontSize(for: dictation.indicatorStyle))) pt"
    }

    var body: some View {
        Form {
            Section(localizedAppText("Floating Indicator", de: "Indikator", zh: "悬浮指示器")) {
                IndicatorStylePicker()
                    .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                    .listRowBackground(Color.clear)

                Picker(String(localized: "Theme"), selection: $dictation.indicatorTheme) {
                    ForEach(IndicatorTheme.allCases, id: \.self) { theme in
                        Text(theme.title).tag(theme)
                    }
                }
                .pickerStyle(.segmented)

                if dictation.indicatorTheme == .glass {
                    Text(String(localized: "Glass follows your system appearance and uses Liquid Glass on macOS 26. Earlier versions show a translucent material."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section(localizedAppText("Layout & Behavior", de: "Layout & Verhalten", zh: "位置与显示内容")) {
                Picker(String(localized: "Visibility"), selection: $dictation.notchIndicatorVisibility) {
                    Text(String(localized: "Always visible")).tag(NotchIndicatorVisibility.always)
                    Text(String(localized: "Only during activity")).tag(NotchIndicatorVisibility.duringActivity)
                    Text(String(localized: "Never")).tag(NotchIndicatorVisibility.never)
                }

                if dictation.notchIndicatorVisibility == .never {
                    Text(String(localized: "Errors still appear briefly so you can react to them."))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if !showMenuBarIcon {
                        Label {
                            Text(String(localized: "The menu bar icon is hidden too, so nothing on screen shows that a recording is running."))
                        } icon: {
                            Image(systemName: "eye.slash")
                                .accessibilityHidden(true)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }

                Picker(String(localized: "Display"), selection: $dictation.notchIndicatorDisplay) {
                    Text(String(localized: "Active Screen")).tag(NotchIndicatorDisplay.activeScreen)
                    Text(String(localized: "Primary Screen")).tag(NotchIndicatorDisplay.primaryScreen)
                    Text(String(localized: "Built-in Display")).tag(NotchIndicatorDisplay.builtInScreen)
                }

                Picker(String(localized: "Position"), selection: $dictation.overlayPosition) {
                    Text(String(localized: "Top")).tag(OverlayPosition.top)
                    Text(String(localized: "Bottom")).tag(OverlayPosition.bottom)
                }

                Picker(
                    localizedAppText("Capsule Content", de: "Kapsel-Inhalt", zh: "胶囊内容"),
                    selection: $dictation.notchIndicatorRightContent
                ) {
                    notchContentPickerOptions
                }

                if NotchIndicatorContent.showsModel(
                    style: .minimal,
                    left: dictation.notchIndicatorLeftContent,
                    right: dictation.notchIndicatorRightContent
                ) {
                    Text(String(localized: "During a dictation, click the model to choose the model for the next dictation."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Toggle(
                    String(localized: "Show indicator in screen recordings and screen shares"),
                    isOn: $dictation.indicatorVisibleInScreenCaptures
                )

                Text(String(localized: "Turn this off to hide the indicator from supported capture apps while keeping it visible on your display."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if supportsTranscriptPreview {
                Section(localizedAppText("Live Transcript Preview", de: "Live-Vorschau", zh: "实时转写预览")) {
                    Toggle(String(localized: "Show live transcript preview"), isOn: $dictation.indicatorTranscriptPreviewEnabled)

                    Picker(String(localized: "Live preview engine"), selection: $dictation.livePreviewEngineId) {
                        Text(String(localized: "Match dictation engine")).tag(nil as String?)
                        Divider()
                        ForEach(previewEngineOptions, id: \.providerId) { engine in
                            EngineNameLabel(
                                engine: engine,
                                note: dictation.canUseEngineForPreview(engine) ? nil : String(localized: "not ready")
                            )
                            .tag(engine.providerId as String?)
                            .disabled(!dictation.canUseEngineForPreview(engine))
                        }
                    }
                    .disabled(!dictation.indicatorTranscriptPreviewEnabled)

                    if dictation.indicatorTranscriptPreviewEnabled, dictation.livePreviewEngineId != nil {
                        Text(String(localized: "The live preview runs on this engine while the final transcription still uses your dictation engine. A fast local engine avoids extra network requests while you speak."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if dictation.indicatorTranscriptPreviewEnabled,
                              dictation.livePreviewUsesLocalEngineInsteadOfDictationEngine {
                        Text(String(localized: "Your dictation engine has no live stream. So that your audio is not uploaded again every few seconds, the preview uses a loaded local engine for your language, such as Apple Speech. Without one, no preview is shown."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    LabeledContent(String(localized: "Live transcript size")) {
                        HStack(spacing: 12) {
                            Slider(value: indicatorTranscriptPreviewSliderValue, in: 0...8, step: 1)
                                .frame(width: 180)

                            Text(verbatim: indicatorTranscriptPreviewSizeLabel)
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 54, alignment: .trailing)
                        }
                    }
                    .disabled(!dictation.indicatorTranscriptPreviewEnabled)

                    if !dictation.indicatorTranscriptPreviewEnabled {
                        Text(String(localized: "When disabled, TypeWhisper skips live transcript requests for the indicator and only runs the final transcription after you stop recording."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section(String(localized: "Menu Bar & Dock")) {
                Picker(String(localized: "App visibility"), selection: Binding(
                    get: { appVisibilityMode },
                    set: { appVisibilityMode = $0 }
                )) {
                    Text(String(localized: "Menu bar icon")).tag(AppVisibilityMode.menuBar)
                    Text(String(localized: "Dock icon")).tag(AppVisibilityMode.dock)
                    Text(String(localized: "Dock icon only while a window is open")).tag(AppVisibilityMode.dockWhileWindowOpen)
                }

                Text(appVisibilityDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 500, minHeight: 300)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                let isLiveActivity = dictation.state != .idle || recorder.indicatorState == .recording
                Button {
                    previewSession.toggle()
                } label: {
                    StudioStatusPill(
                        text: previewSession.isActive
                            ? localizedAppText("Stop Preview", de: "Vorschau stoppen", zh: "停止预览")
                            : localizedAppText("Preview on Screen", de: "Auf Bildschirm testen", zh: "屏幕预览"),
                        style: previewSession.isActive ? .ready : .neutral,
                        systemImage: previewSession.isActive ? "stop.fill" : "play.fill"
                    )
                }
                .buttonStyle(.plain)
                .disabled(isLiveActivity)
                .help(
                    previewSession.isActive
                        ? localizedAppText(
                            "Stop showing the test indicator on screen.",
                            de: "Test-Indikator auf dem Bildschirm ausblenden.",
                            zh: "关闭屏幕上的悬浮胶囊预览。"
                        )
                        : localizedAppText(
                            "Preview the selected capsule on your screen. Starting a real dictation or leaving Settings stops the preview automatically.",
                            de: "Ausgewählte Kapsel auf dem Bildschirm testen. Ein echtes Diktat beendet die Vorschau automatisch.",
                            zh: "在屏幕上预览当前胶囊样式；开始真实听写或切出设置窗口时会自动停止预览。"
                        )
                )
            }
        }
    }

    @ViewBuilder
    private var notchContentPickerOptions: some View {
        Text(String(localized: "Recording Indicator")).tag(NotchIndicatorContent.indicator)
        Text(String(localized: "Timer")).tag(NotchIndicatorContent.timer)
        Text(String(localized: "Waveform")).tag(NotchIndicatorContent.waveform)
        Text(localizedAppText("Workflow", de: "Workflow")).tag(NotchIndicatorContent.profile)
        Text(String(localized: "Model")).tag(NotchIndicatorContent.model)
        Text(String(localized: "None")).tag(NotchIndicatorContent.none)
    }
}
