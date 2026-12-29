import AppKit
import SwiftUI

struct HomeSettingsView: View {
    @ObservedObject private var viewModel = HomeViewModel.shared
    @ObservedObject private var dictation = DictationViewModel.shared
    @ObservedObject private var license = LicenseService.shared
    @ObservedObject private var statistics = StatisticsViewModel.shared
    @ObservedObject private var modelManager = ServiceContainer.shared.modelManagerService
    @ObservedObject private var pluginManager = PluginManager.shared
    @ObservedObject private var audioDevice = ServiceContainer.shared.audioDeviceService
    @ObservedObject private var managedPolicyService = ServiceContainer.shared.managedPolicyService
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared
    @AppStorage(UserDefaultsKeys.workUsagePromptDismissed) private var workUsagePromptDismissed = false
    @AppStorage(UserDefaultsKeys.capsuleWaveformStyle) private var waveformStyle: CapsuleWaveformStyle = .siri27
    @State private var copiedRecordID: UUID?
    @State private var hoveredRecordID: UUID?
    @State private var copyFeedbackTask: Task<Void, Never>?

    var body: some View {
        dashboardView
            .onDisappear {
                copyFeedbackTask?.cancel()
                copiedRecordID = nil
            }
    }

    private var dashboardView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SettingsLayoutMetrics.sectionSpacing) {
                if needsPermissions {
                    permissionsBanner
                }

                // Live studio configuration overview
                quickStatusGrid

                // Activity snapshot or first-dictation prompt
                if viewModel.hasAnyTranscriptions {
                    statisticsSummarySection
                } else {
                    gettingStartedCard
                }

                // Recent transcriptions
                recentTranscriptionsSection

                if license.shouldShowWorkUsagePrompt && !workUsagePromptDismissed
                    && !ManagedPromptPolicy.suppressesOptionalPrompts(managedPolicyService.current) {
                    workUsageCard
                }

                #if DEBUG
                if !AppConstants.isScreenshotAutomation {
                    HStack(spacing: 8) {
                        Spacer()
                        Button("Seed Demo Data") {
                            let historyService = ServiceContainer.shared.historyService
                            historyService.seedDemoData()
                            ServiceContainer.shared.usageStatisticsService.replaceWithHistoryRecords(historyService.allRecords())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.orange)
                        .font(.caption)
                        Button("Clear All Data") {
                            let historyService = ServiceContainer.shared.historyService
                            historyService.clearAll()
                            ServiceContainer.shared.usageStatisticsService.clearUsageStatistics()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.red)
                        .font(.caption)
                    }
                }
                #endif
            }
            .padding(SettingsLayoutMetrics.pagePadding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .frame(minWidth: 500, minHeight: 400)
    }

    // MARK: - Studio Status Bento Grid

    private var activeModelTitle: String {
        if let providerId = modelManager.selectedProviderId,
           let engine = pluginManager.transcriptionEngine(for: providerId),
           let selectedId = engine.selectedModelId,
           let model = engine.transcriptionModels.first(where: { $0.id == selectedId }) {
            return model.displayName
        }
        return modelManager.activeModelName ?? localizedAppText("No Model Selected", de: "Kein Modell gewählt", zh: "未选择模型")
    }

    private var activeEngineSubtitle: String {
        modelManager.activeEngineName ?? localizedAppText("Choose an engine to begin", de: "Engine auswählen", zh: "点击选择并下载模型")
    }

    private var activeMicrophoneTitle: String {
        if let uid = audioDevice.selectedDeviceUID,
           let device = audioDevice.inputDevices.first(where: { $0.uid == uid }) {
            return audioDevice.displayName(for: device)
        }
        return String(localized: "System Default")
    }

    private var audioBehaviorSummary: String {
        if dictation.audioDuckingEnabled {
            if dictation.audioDuckingLevel == 0 {
                return localizedAppText("Auto-Mute (0%)", de: "Stumm (0%)", zh: "录音自动静音 0%")
            }
            let pct = dictation.audioDuckingLevel.formatted(.percent.precision(.fractionLength(0)))
            return localizedAppText("Duck to \(pct)", de: "Absenken \(pct)", zh: "录音压低至 \(pct)")
        }
        if dictation.mediaPauseEnabled {
            return localizedAppText("Pause Media", de: "Medien pausieren", zh: "自动暂停媒体")
        }
        return localizedAppText("Normal Audio", de: "Standard-Audio", zh: "保持系统音量")
    }

    private var indicatorSubtitle: String {
        switch dictation.indicatorStyle {
        case .minimal:
            let wave = waveformStyle == .codex ? "Codex" : "Siri27"
            return localizedAppText("Capsule · \(wave)", de: "Kapsel · \(wave)", zh: "极简胶囊 · \(wave)")
        case .overlay:
            return String(localized: "Overlay") + " · " + dictation.indicatorTheme.title
        case .notch:
            return String(localized: "Notch") + " · " + dictation.indicatorTheme.title
        }
    }

    private var quickStatusGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            StudioSectionHeader(
                localizedAppText("Active Setup", de: "Aktive Konfiguration", zh: "当前配置状态"),
                subtitle: localizedAppText(
                    "Click any card to jump directly to its settings.",
                    de: "Klicke auf eine Karte, um direkt zu den Einstellungen zu springen.",
                    zh: "点击任意卡片即可直达对应设置。"
                )
            )

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                spacing: 12
            ) {
                OverviewStatusCard(
                    title: localizedAppText("Speech Model", de: "Sprachmodell", zh: "语音模型"),
                    headline: activeModelTitle,
                    subtitle: activeEngineSubtitle,
                    iconName: "cpu.fill",
                    iconTone: .electricBlue,
                    badge: {
                        StudioStatusPill(
                            text: modelManager.isDictationModelLoading
                                ? localizedAppText("Loading", de: "Lädt", zh: "加载中")
                                : (modelManager.isModelReady
                                    ? localizedAppText("Ready", de: "Bereit", zh: "已就绪")
                                    : localizedAppText("Not Ready", de: "Nicht bereit", zh: "未就绪")),
                            style: modelManager.isDictationModelLoading
                                ? .loading
                                : (modelManager.isModelReady ? .ready : .warning)
                        )
                    }
                ) {
                    let pluginId = modelManager.selectedProviderId.flatMap {
                        pluginManager.installedTranscriptionPlugin(for: $0)?.id
                    }
                    settingsNavigation.openModels(focusedPluginId: pluginId)
                }

                OverviewStatusCard(
                    title: localizedAppText("Dictation Shortcut", de: "Diktat-Kurzbefehl", zh: "听写快捷键"),
                    headline: primaryHotkeyModeLabel,
                    subtitle: localizedAppText("Press in any app to dictate", de: "In jeder App zum Diktieren drücken", zh: "在任意应用中触发听写"),
                    iconName: "command",
                    iconTone: .amber,
                    badge: {
                        if !primaryHotkeyLabel.isEmpty {
                            StudioKeycap(label: primaryHotkeyLabel, compact: true)
                        } else {
                            StudioStatusPill(
                                text: localizedAppText("Unset", de: "Offen", zh: "未设置"),
                                style: .warning
                            )
                        }
                    }
                ) {
                    settingsNavigation.navigate(to: .hotkeys)
                }

                OverviewStatusCard(
                    title: localizedAppText("Microphone & Mute", de: "Mikrofon & Stumm", zh: "麦克风与静音"),
                    headline: activeMicrophoneTitle,
                    subtitle: audioBehaviorSummary,
                    iconName: "mic.fill",
                    iconTone: .coral,
                    badge: {
                        StudioStatusPill(
                            text: dictation.audioDuckingEnabled && dictation.audioDuckingLevel == 0
                                ? localizedAppText("Muted", de: "Stumm", zh: "自动静音")
                                : localizedAppText("Audio", de: "Audio", zh: "音频"),
                            style: dictation.audioDuckingEnabled && dictation.audioDuckingLevel == 0 ? .active : .neutral,
                            systemImage: dictation.audioDuckingEnabled && dictation.audioDuckingLevel == 0 ? "speaker.slash.fill" : "waveform"
                        )
                    }
                ) {
                    settingsNavigation.openDictation(.soundAndMute)
                }

                OverviewStatusCard(
                    title: localizedAppText("Floating Indicator", de: "Indikator", zh: "悬浮胶囊"),
                    headline: indicatorSubtitle,
                    subtitle: dictation.indicatorTheme.title,
                    iconName: "sparkles",
                    iconTone: .cyan,
                    badge: {
                        indicatorMiniSwatch
                    }
                ) {
                    settingsNavigation.navigate(to: .appearance)
                }
            }
        }
    }

    @ViewBuilder
    private var indicatorMiniSwatch: some View {
        HStack(spacing: 3) {
            if dictation.indicatorStyle == .minimal && dictation.notchIndicatorRightContent == .waveform {
                if waveformStyle == .codex {
                    CodexWaveView.thumbnail
                } else {
                    SiriWaveView(source: .preview(animated: false))
                        .frame(width: 34, height: 14)
                }
            } else {
                Circle()
                    .fill(Color.red)
                    .frame(width: 4, height: 4)
                Text("0:12")
                    .font(.system(size: 8, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .padding(.horizontal, 7)
        .frame(height: 20)
        .background(.black.opacity(0.88), in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
        )
    }

    private var primaryHotkeyModeLabel: String {
        if !DictationSettingsHandler.loadHotkeys(for: .hybrid).isEmpty {
            return String(localized: "Hybrid")
        }
        if !DictationSettingsHandler.loadHotkeys(for: .pushToTalk).isEmpty {
            return String(localized: "Push-to-Talk")
        }
        if !DictationSettingsHandler.loadHotkeys(for: .toggle).isEmpty {
            return String(localized: "Toggle")
        }
        return localizedAppText("No Shortcut", de: "Kein Kurzbefehl", zh: "未绑定快捷键")
    }

    // MARK: - Statistics summary

    private var statisticsSummarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            StudioSectionHeader(String(localized: "Your Activity")) {
                Button {
                    viewModel.navigateToStatistics = true
                } label: {
                    HStack(spacing: 4) {
                        Text(String(localized: "View all statistics"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "View your statistics"))
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                statisticsSummaryCard(
                    title: String(localized: "Words"),
                    value: "\(statistics.wordsCount)",
                    systemImage: "text.word.spacing"
                )
                statisticsSummaryCard(
                    title: String(localized: "Avg. WPM"),
                    value: statistics.averageWPM,
                    systemImage: "speedometer"
                )
                statisticsSummaryCard(
                    title: String(localized: "Apps Used"),
                    value: "\(statistics.appsUsed)",
                    systemImage: "app.badge"
                )
                statisticsSummaryCard(
                    title: String(localized: "Time Saved"),
                    value: statistics.timeSaved,
                    systemImage: "clock.badge.checkmark",
                    accessibilityValue: StatisticsViewModel.spokenTimeSaved(
                        minutes: statistics.timeSavedMinutes,
                        locale: HistoryAccessibilityText.locale
                    )
                )
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Your Activity"))
    }

    private func statisticsSummaryCard(
        title: String,
        value: String,
        systemImage: String,
        accessibilityValue: String? = nil
    ) -> some View {
        Button {
            viewModel.navigateToStatistics = true
        } label: {
            StatisticsMetricCard(title: title, value: value, systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(title), \(accessibilityValue ?? statisticsSpokenValue(value))"))
        .accessibilityAddTraits(.isButton)
    }

    private var workUsageCard: some View {
        SettingsCard(accent: .accentColor) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(localizedAppText("Need commercial license terms?", de: "Brauchst du kommerzielle Lizenzbedingungen?"))
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text(localizedAppText(
                            "Pricing, lifetime options, procurement, and support are clearer on the website.",
                            de: "Preise, Lifetime-Optionen, Beschaffung und Support sind auf der Website klarer erklärt."
                        ))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        workUsagePromptDismissed = true
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Close"))
                }

                HStack(spacing: 10) {
                    Button {
                        NSWorkspace.shared.open(AppConstants.Website.pricingURL)
                    } label: {
                        Label(localizedAppText("See licensing on the website", de: "Lizenzierung auf der Website ansehen"), systemImage: "globe")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button(localizedAppText("Not now", de: "Später")) {
                        workUsagePromptDismissed = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    // MARK: - Recent Transcriptions

    private var recentTranscriptionsSection: some View {
        SettingsCard {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    ManagedAppWindowOpener.shared.open(id: "history")
                } label: {
                    HStack(spacing: 8) {
                        StudioSidebarIcon(systemName: "clock.arrow.circlepath", tone: .cobalt, size: 18)
                        Text(String(localized: "Recent Transcriptions"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(String(localized: "View all history"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(String(localized: "View all history"))
                .accessibilityAddTraits(.isButton)

                if viewModel.recentTranscriptions.isEmpty {
                    dictationShortcutHint
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 56)
                } else {
                    VStack(spacing: 2) {
                        ForEach(viewModel.recentTranscriptions, id: \.id) { record in
                            let isHovered = hoveredRecordID == record.id
                            HStack(spacing: 10) {
                                Button {
                                    openInHistory(record)
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(record.displayText)
                                                .lineLimit(1)
                                                .truncationMode(.tail)
                                                .font(.body)
                                                .foregroundStyle(.primary)
                                            HStack(spacing: 5) {
                                                Text(record.timestamp, format: .relative(presentation: .named))
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                if let appName = record.appName {
                                                    Text("·")
                                                        .font(.caption)
                                                        .foregroundStyle(.quaternary)
                                                    Text(appName)
                                                        .font(.caption)
                                                        .foregroundStyle(.tertiary)
                                                }
                                            }
                                        }
                                        Spacer()
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(recentTranscriptionAccessibilityLabel(record))
                                .accessibilityHint(localizedAppText(
                                    "Opens this transcription in History.",
                                    de: "Öffnet diese Transkription im Verlauf.",
                                    ja: "この文字起こしを履歴で開きます。",
                                    zh: "在历史记录中打开此转录。"
                                ))
                                .accessibilityAction(named: Text(String(localized: "Copy"))) {
                                    copyTranscription(record)
                                }

                                if copiedRecordID == record.id {
                                    Label(String(localized: "Copied"), systemImage: "checkmark")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.green)
                                } else if isHovered {
                                    Button {
                                        copyTranscription(record)
                                    } label: {
                                        Image(systemName: "doc.on.doc")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.borderless)
                                    .help(String(localized: "Copy"))
                                }

                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isHovered ? Color.primary.opacity(0.05) : Color.clear)
                            )
                            .onHover { hovering in
                                hoveredRecordID = hovering ? record.id : (hoveredRecordID == record.id ? nil : hoveredRecordID)
                            }
                            .contextMenu {
                                Button {
                                    copyTranscription(record)
                                } label: {
                                    Label(String(localized: "Copy"), systemImage: "doc.on.doc")
                                }
                                Button {
                                    openInHistory(record)
                                } label: {
                                    Label(String(localized: "Open in History"), systemImage: "clock.arrow.circlepath")
                                }
                            }

                            if record.id != viewModel.recentTranscriptions.last?.id {
                                Divider()
                                    .opacity(0.45)
                                    .padding(.horizontal, 8)
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Recent Transcriptions"))
    }

    private func recentTranscriptionAccessibilityLabel(_ record: TranscriptionRecord) -> String {
        var parts = [
            record.displayText,
            record.timestamp.formatted(.relative(presentation: .named).locale(HistoryAccessibilityText.locale))
        ]
        if let appName = record.appName, !appName.isEmpty {
            parts.append(appName)
        }
        if copiedRecordID == record.id {
            parts.append(String(localized: "Copied to clipboard"))
        }
        return parts.joined(separator: ", ")
    }

    private func openInHistory(_ record: TranscriptionRecord) {
        HistoryViewModel.shared.requestOpenRecord(withID: record.id)
        ManagedAppWindowOpener.shared.open(id: "history")
    }

    private func copyTranscription(_ record: TranscriptionRecord) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(record.displayText, forType: .string)
        copyFeedbackTask?.cancel()
        copiedRecordID = record.id
        ServiceContainer.shared.accessibilityAnnouncementService.announce(String(localized: "Copied to clipboard"))
        copyFeedbackTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(2))
                copiedRecordID = nil
            } catch {}
        }
    }

    // MARK: - Getting Started Card

    private var primaryHotkeyLabel: String {
        if !DictationSettingsHandler.loadHotkeys(for: .hybrid).isEmpty {
            return dictation.hybridHotkeyLabel
        }
        if !DictationSettingsHandler.loadHotkeys(for: .pushToTalk).isEmpty {
            return dictation.pttHotkeyLabel
        }
        if !DictationSettingsHandler.loadHotkeys(for: .toggle).isEmpty {
            return dictation.toggleHotkeyLabel
        }
        return dictation.hybridHotkeyLabel
    }

    private var dictationShortcutHint: Text {
        let shortcut = primaryHotkeyLabel
        if shortcut.isEmpty {
            return Text("Set a dictation shortcut...")
        }
        return Text("Press \(Text(verbatim: shortcut).bold()) in any app to get started.")
    }

    private var gettingStartedCard: some View {
        SettingsCard {
            HStack(spacing: 16) {
                StudioSidebarIcon(systemName: "mic.fill", tone: .coral, size: 38)

                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Ready to start dictating?"))
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)

                    dictationShortcutHint
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                if !primaryHotkeyLabel.isEmpty {
                    StudioKeycap(label: primaryHotkeyLabel)
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Permissions Banner

    private var needsPermissions: Bool {
#if APPSTORE
        dictation.needsMicPermission || dictation.needsAccessibilityPermission
            || dictation.needsInputMonitoringPermission
#else
        dictation.needsMicPermission || dictation.needsAccessibilityPermission
#endif
    }

    private var permissionsBanner: some View {
        VStack(spacing: 10) {
            if dictation.needsMicPermission {
                HStack {
                    Label(
                        String(localized: "Microphone access required"),
                        systemImage: "mic.slash.fill"
                    )
                    .font(.callout.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(String(localized: "Grant Access")) {
                        dictation.requestMicPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.small)
                    .fixedSize()
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(String(localized: "Microphone access required"))
                .onAppear { dictation.requestMicPermissionIfUndetermined() }
            }
#if APPSTORE
            if dictation.needsAccessibilityPermission {
                AppStorePermissionRow(dictation: dictation, kind: .accessibility)
            }
            if dictation.needsInputMonitoringPermission {
                AppStorePermissionRow(dictation: dictation, kind: .inputMonitoring)
            }
#else
            if dictation.needsAccessibilityPermission {
                HStack {
                    Label(
                        AccessibilityPermissionPane.neededToPasteText(),
                        systemImage: "lock.shield.fill"
                    )
                    .font(.callout.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(String(localized: "Grant Access")) {
                        dictation.requestAccessibilityPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.small)
                    .fixedSize()
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(AccessibilityPermissionPane.neededToPasteText())
            }
#endif
        }
        .foregroundStyle(.red)
        .padding(SettingsLayoutMetrics.cardPadding)
        .background(Color.red.opacity(0.085), in: RoundedRectangle(cornerRadius: SettingsLayoutMetrics.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: SettingsLayoutMetrics.cardCornerRadius, style: .continuous)
                .strokeBorder(Color.red.opacity(0.22), lineWidth: 0.75)
        )
    }
}

private struct OverviewStatusCard<Badge: View>: View {
    let title: String
    let headline: String
    let subtitle: String
    let iconName: String
    let iconTone: StudioIconTone
    @ViewBuilder let badge: () -> Badge
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            SettingsCard(hovered: isHovered) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 8) {
                        StudioSidebarIcon(systemName: iconName, tone: iconTone, size: 22)

                        Text(title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        badge()
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(headline)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .truncationMode(.tail)

                            Spacer(minLength: 4)

                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(isHovered ? .secondary : .tertiary)
                        }

                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: SettingsLayoutMetrics.cardCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(headline), \(subtitle)")
    }
}
