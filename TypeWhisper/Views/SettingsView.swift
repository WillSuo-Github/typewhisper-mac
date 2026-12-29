import SwiftUI
import AppKit
import TypeWhisperPluginSDK

enum SettingsTab: Hashable {
    case home, general, appearance, dictation, models, hotkeys, recorder, speakers
    case dictationRecovery, fileTranscription, history, statistics, dictionary, snippets, workflows, profiles, prompts, premium, integrations, advanced, license, about
    case plugin(pluginId: String, itemId: String)
    case installedPlugin(pluginId: String)
}

private enum SidebarStatusDot {
    case ready
    case warning
    case error

    var color: Color {
        switch self {
        case .ready: .green
        case .warning: .orange
        case .error: .red
        }
    }
}

private struct SettingsDestination: Identifiable, Hashable {
    let tab: SettingsTab
    let title: String
    let pageTitle: String
    let systemImage: String
    let iconTone: StudioIconTone
    let badge: Int?
    var statusDot: SidebarStatusDot?
    var searchKeywords: [String] = []

    var id: SettingsTab { tab }
}

private struct SettingsDestinationSection: Identifiable {
    let id: String
    let title: String?
    let destinations: [SettingsDestination]
}

struct SettingsView: View {
    @State private var selectedTab: SettingsTab
    @ObservedObject private var fileTranscription = FileTranscriptionViewModel.shared
    @ObservedObject private var dictationRecovery = DictationRecoveryViewModel.shared
    @ObservedObject private var registryService = PluginRegistryService.shared
    @ObservedObject private var homeViewModel = HomeViewModel.shared
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared
    @ObservedObject private var pluginManager = PluginManager.shared
    @ObservedObject private var modelManager = ServiceContainer.shared.modelManagerService
    @ObservedObject private var dictation = DictationViewModel.shared

    init() {
        _selectedTab = State(initialValue: Self.canonicalSidebarTab(for: Self.initialScreenshotTab))
    }

    private static var initialScreenshotTab: SettingsTab {
        guard AppConstants.isScreenshotAutomation else { return .home }

        switch AppConstants.screenshotState {
        case "general": return .general
        case "indicator-settings", "appearance": return .appearance
        case "indicator", "indicator-model-menu": return .home
        case "recording": return .dictation
        case "recovery": return .dictationRecovery
        case "hotkeys": return .hotkeys
        case "file-transcription", "file-transcription-queue": return .fileTranscription
        case "speakers": return .speakers
        case "recorder", "recorder-queue", "recorder-folders", "recorder-folder-unavailable", "recorder-meetings":
            return .recorder
        case "history": return .history
        case "statistics": return .statistics
        case "dictionary", "dictionary-term-packs", "dictionary-local-term-packs", "dictionary-local-term-pack-error",
             "dictionary-local-term-pack-replace":
            return .dictionary
        case "snippets": return .snippets
        case "workflows": return .workflows
        case "premium": return .premium
        case "plugins", "integrations-available", "integrations-local": return .integrations
        case "advanced": return .advanced
        case "license": return .license
        case "about": return .about
        default: return .home
        }
    }

    private static func canonicalSidebarTab(for tab: SettingsTab) -> SettingsTab {
        switch tab {
        case .statistics:
            return .home
        case .integrations, .installedPlugin:
            return .models
        case .dictationRecovery:
            return .history
        case .snippets:
            return .dictionary
        case .profiles, .prompts:
            return .workflows
        case .speakers:
            return .fileTranscription
        case .license, .premium:
            return .about
        default:
            return tab
        }
    }

    private var needsPermissions: Bool {
#if APPSTORE
        dictation.needsMicPermission || dictation.needsAccessibilityPermission
            || dictation.needsInputMonitoringPermission
#else
        dictation.needsMicPermission || dictation.needsAccessibilityPermission
#endif
    }

    private var installedPluginSearchTerms: [String] {
        var terms: [String] = []
        for plugin in pluginManager.loadedPlugins where plugin.id != SpeakerTranscriptCoordinator.bundledPluginID {
            terms.append(plugin.manifest.name)
            if let engine = plugin.instance as? any TranscriptionEnginePlugin {
                terms.append(engine.providerDisplayName)
                terms.append(contentsOf: engine.transcriptionModels.map(\.displayName))
            }
        }
        return terms
    }

    private var destinationSections: [SettingsDestinationSection] {
        let modelStatusDot: SidebarStatusDot = modelManager.isModelReady ? .ready : .warning

        let overviewSection = SettingsDestinationSection(
            id: "overview",
            title: nil,
            destinations: [
                SettingsDestination(
                    tab: .home,
                    title: localizedAppText("Overview", de: "Übersicht", zh: "概览"),
                    pageTitle: localizedAppText("Overview", de: "Übersicht", zh: "概览"),
                    systemImage: "square.grid.2x2.fill",
                    iconTone: .indigo,
                    badge: nil,
                    searchKeywords: [
                        "Home", "Dashboard", "Statistics", "Stats", "Activity", "Words", "WPM",
                        "概览", "主页", "首页", "仪表盘", "统计", "字数", "活动"
                    ]
                )
            ]
        )

        let dictationSection = SettingsDestinationSection(
            id: "dictation",
            title: localizedAppText("Dictation", de: "Diktat", zh: "听写"),
            destinations: [
                SettingsDestination(
                    tab: .dictation,
                    title: localizedAppText("Dictation & Audio", de: "Diktat & Audio", zh: "听写与音频"),
                    pageTitle: localizedAppText("Dictation & Audio", de: "Diktat & Audio", zh: "听写与音频"),
                    systemImage: "mic.fill",
                    iconTone: .coral,
                    badge: nil,
                    statusDot: needsPermissions ? .error : nil,
                    searchKeywords: [
                        "Dictation", "Language", "Spoken Language", "Microphone", "Mic", "Gain",
                        "Audio Ducking", "Mute", "Volume", "Media Pause", "Sound", "Clipboard",
                        "Formatting", "Punctuation", "Terminal", "Permissions", "Cancellation",
                        "听写", "语音", "语言", "麦克风", "静音", "音频压低", "音量", "提示音", "剪贴板", "格式", "权限"
                    ]
                ),
                SettingsDestination(
                    tab: .models,
                    title: localizedAppText("Models & Engines", de: "Modelle & Engines", zh: "模型与引擎"),
                    pageTitle: localizedAppText("Models & Engines", de: "Modelle & Engines", zh: "模型与引擎"),
                    systemImage: "cpu.fill",
                    iconTone: .electricBlue,
                    badge: registryService.availableUpdatesCount > 0 ? registryService.availableUpdatesCount : nil,
                    statusDot: registryService.availableUpdatesCount > 0 ? nil : modelStatusDot,
                    searchKeywords: [
                        "Models", "Model", "Download", "Engine", "Engines", "Plugins", "Discover",
                        "Local", "Cloud", "Whisper", "Parakeet", "Cohere", "Apple Speech", "Auto-unload",
                        "模型", "下载模型", "引擎", "插件", "本地模型", "云端", "卸载"
                    ] + installedPluginSearchTerms
                ),
                SettingsDestination(
                    tab: .hotkeys,
                    title: localizedAppText("Shortcuts", de: "Kurzbefehle", zh: "快捷键"),
                    pageTitle: localizedAppText("Shortcuts", de: "Kurzbefehle", zh: "快捷键"),
                    systemImage: "command",
                    iconTone: .amber,
                    badge: nil,
                    searchKeywords: [
                        "Hotkeys", "Shortcuts", "Keyboard", "Fn", "Push-to-Talk", "Hybrid", "Toggle", "Undo",
                        "快捷键", "热键", "键盘", "按住说话"
                    ]
                ),
                SettingsDestination(
                    tab: .appearance,
                    title: String(localized: "Appearance"),
                    pageTitle: String(localized: "Appearance"),
                    systemImage: "sparkles",
                    iconTone: .cyan,
                    badge: nil,
                    searchKeywords: [
                        "Appearance", "Indicator", "Capsule", "Overlay", "Notch", "Waveform", "Siri27", "Codex",
                        "Glass", "Theme", "Menu Bar", "Dock", "Live Preview",
                        "外观", "浮窗", "悬浮窗", "胶囊", "波形", "液态玻璃", "菜单栏", "程序坞"
                    ]
                )
            ]
        )

        let workspaceSection = SettingsDestinationSection(
            id: "workspace",
            title: localizedAppText("Workspace", de: "Arbeitsbereich", zh: "工作区"),
            destinations: [
                SettingsDestination(
                    tab: .history,
                    title: localizedAppText("History & Recovery", de: "Verlauf & Rettung", zh: "历史与恢复"),
                    pageTitle: localizedAppText("History & Recovery", de: "Verlauf & Rettung", zh: "历史与恢复"),
                    systemImage: "clock.arrow.circlepath",
                    iconTone: .cobalt,
                    badge: dictationRecovery.recoveries.isEmpty ? nil : dictationRecovery.recoveries.count,
                    searchKeywords: [
                        "History", "Sync", "Recovery", "Audio", "Retention", "Inbox",
                        "历史", "记录", "同步", "恢复", "录音恢复"
                    ]
                ),
                SettingsDestination(
                    tab: .dictionary,
                    title: localizedAppText("Dictionary & Snippets", de: "Wörterbuch & Snippets", zh: "词库与片段"),
                    pageTitle: localizedAppText("Dictionary & Snippets", de: "Wörterbuch & Snippets", zh: "词库与片段"),
                    systemImage: "text.book.closed.fill",
                    iconTone: .emerald,
                    badge: nil,
                    searchKeywords: [
                        "Dictionary", "Vocabulary", "Terms", "Corrections", "Term Packs", "Snippets", "Expansion",
                        "词典", "词库", "词汇", "纠错", "文本片段", "短语"
                    ]
                ),
                SettingsDestination(
                    tab: .workflows,
                    title: localizedAppText("Workflows", de: "Workflows", zh: "工作流"),
                    pageTitle: localizedAppText("Workflows", de: "Workflows", zh: "工作流"),
                    systemImage: "point.3.connected.trianglepath.dotted",
                    iconTone: .violet,
                    badge: nil,
                    searchKeywords: [
                        "Workflows", "Prompts", "Profiles", "AI", "LLM", "Fallback", "Automation",
                        "工作流", "提示词", "自动化", "AI"
                    ]
                )
            ]
        )

        let captureSection = SettingsDestinationSection(
            id: "capture",
            title: localizedAppText("Capture", de: "Aufnahme", zh: "录音与文件"),
            destinations: [
                SettingsDestination(
                    tab: .recorder,
                    title: String(localized: "settings.tab.recorder"),
                    pageTitle: String(localized: "settings.tab.recorder"),
                    systemImage: "waveform.circle.fill",
                    iconTone: .rose,
                    badge: nil,
                    searchKeywords: [
                        "Recorder", "Audio Recorder", "Meetings", "Calendar", "System Audio",
                        "录音", "录音机", "会议", "系统音频"
                    ]
                ),
                SettingsDestination(
                    tab: .fileTranscription,
                    title: localizedAppText("Files & Speakers", de: "Dateien & Sprecher", zh: "文件与说话人"),
                    pageTitle: localizedAppText("Files & Speakers", de: "Dateien & Sprecher", zh: "文件与说话人"),
                    systemImage: "doc.text.fill",
                    iconTone: .slate,
                    badge: nil,
                    searchKeywords: [
                        "File Transcription", "Files", "Watch Folder", "Speakers", "Diarization", "Audio", "Video",
                        "文件", "文件转录", "监控文件夹", "说话人", "声纹"
                    ]
                )
            ]
        )

        let systemSection = SettingsDestinationSection(
            id: "system",
            title: localizedAppText("System", de: "System", zh: "系统"),
            destinations: [
                SettingsDestination(
                    tab: .general,
                    title: String(localized: "General"),
                    pageTitle: String(localized: "General"),
                    systemImage: "gearshape.fill",
                    iconTone: .graphite,
                    badge: nil,
                    searchKeywords: [
                        "General", "App Language", "Launch at Login", "Startup", "Updates", "API Keys", "iCloud",
                        "通用", "应用语言", "开机启动", "更新"
                    ]
                ),
                SettingsDestination(
                    tab: .advanced,
                    title: String(localized: "Advanced"),
                    pageTitle: String(localized: "Advanced"),
                    systemImage: "slider.horizontal.3",
                    iconTone: .titanium,
                    badge: nil,
                    searchKeywords: [
                        "Advanced", "Backup", "Restore", "Export", "Import", "Data", "Memory",
                        "API Server", "CLI", "Raycast", "Browser Extension", "Diagnostics",
                        "高级", "备份", "恢复", "导出", "数据", "记忆", "命令行", "浏览器扩展", "诊断"
                    ]
                ),
                SettingsDestination(
                    tab: .about,
                    title: String(localized: "About"),
                    pageTitle: String(localized: "About"),
                    systemImage: "info.circle.fill",
                    iconTone: .charcoal,
                    badge: nil,
                    searchKeywords: [
                        "About", "Version", "Setup Wizard", "License", "Premium", "Supporter", "GPL",
                        "关于", "版本", "向导", "许可", "会员"
                    ]
                )
            ]
        )

        let pluginDestinations = pluginManager.userInterfaceContributions.flatMap { contribution in
            contribution.settingsSidebarItems.map { item in
                SettingsDestination(
                    tab: .plugin(pluginId: contribution.pluginId, itemId: item.id),
                    title: item.title,
                    pageTitle: item.title,
                    systemImage: item.systemImageName,
                    iconTone: .electricBlue,
                    badge: nil,
                    searchKeywords: [item.title, contribution.pluginName]
                )
            }
        }

        var sections = [
            overviewSection,
            dictationSection,
            workspaceSection,
            captureSection,
            systemSection
        ]

        if !pluginDestinations.isEmpty {
            sections.append(
                SettingsDestinationSection(
                    id: "extensions",
                    title: localizedAppText("Extensions", de: "Erweiterungen", zh: "扩展"),
                    destinations: pluginDestinations
                )
            )
        }

        return sections
    }

    private var currentPageTitle: String {
        for section in destinationSections {
            if let match = section.destinations.first(where: { $0.tab == selectedTab }) {
                return match.pageTitle
            }
        }
        return String(localized: "Settings")
    }

    var body: some View {
        Group {
            if #available(macOS 26, *) {
                SettingsNativeSidebarShell(
                    selectedTab: $selectedTab,
                    pageTitle: currentPageTitle,
                    sections: destinationSections,
                    detail: settingsDetail(for:)
                )
            } else if #available(macOS 15, *) {
                SettingsModernShell(
                    selectedTab: $selectedTab,
                    pageTitle: currentPageTitle,
                    sections: destinationSections,
                    detail: { tab in AnyView(settingsDetail(for: tab)) }
                )
            } else {
                SettingsSidebarShell(
                    selectedTab: $selectedTab,
                    pageTitle: currentPageTitle,
                    sections: destinationSections,
                    detail: settingsDetail(for:)
                )
            }
        }
        .frame(minWidth: 940, idealWidth: 1080, minHeight: 620, idealHeight: 720)
        .onAppear {
            applyInitialScreenshotSubtabIfNeeded()
            navigateToFileTranscriptionIfNeeded()
            syncIndicatorPreview()
            selectScreenshotPluginPageIfNeeded()
        }
        .onChange(of: selectedTab) { _, _ in
            syncIndicatorPreview()
        }
        .onDisappear {
            IndicatorPreviewSession.shared.stop()
        }
        .onChange(of: fileTranscription.showFilePickerFromMenu) { _, _ in
            navigateToFileTranscriptionIfNeeded()
        }
        .onChange(of: homeViewModel.navigateToStatistics) { _, navigate in
            if navigate {
                settingsNavigation.overviewPart = .statistics
                selectedTab = .home
                homeViewModel.navigateToStatistics = false
            }
        }
        .onReceive(settingsNavigation.$request.compactMap { $0 }) { request in
            switch request.tab {
            case .profiles, .prompts, .workflows:
                selectedTab = .workflows
                WorkflowsNavigationCoordinator.shared.showMine()
            default:
                selectedTab = Self.canonicalSidebarTab(for: request.tab)
            }
        }
        .onChange(of: pluginManager.loadedPlugins.map(\.id)) { _, pluginIds in
            if let focused = settingsNavigation.focusedPluginId, !pluginIds.contains(focused) {
                settingsNavigation.focusedPluginId = nil
            }
            selectScreenshotPluginPageIfNeeded()
        }
    }

    static func availableTab(_ tab: SettingsTab) -> SettingsTab {
        tab
    }

    private func applyInitialScreenshotSubtabIfNeeded() {
        guard AppConstants.isScreenshotAutomation else { return }
        switch Self.initialScreenshotTab {
        case .statistics:
            settingsNavigation.overviewPart = .statistics
        case .integrations:
            settingsNavigation.modelsPart = .discover
        case .dictationRecovery:
            settingsNavigation.historyPart = .recovery
        case .snippets:
            settingsNavigation.vocabularyPart = .snippets
        case .speakers:
            settingsNavigation.filesPart = .speakers
        case .license:
            settingsNavigation.aboutPart = .license
        case .premium:
            settingsNavigation.aboutPart = .premium
        default:
            break
        }
    }

    private func selectScreenshotPluginPageIfNeeded() {
        guard AppConstants.isScreenshotAutomation,
              AppConstants.screenshotState == "plugins",
              selectedTab == .models,
              let plugin = pluginManager.loadedPlugins
                .filter({ $0.isEnabled && $0.supportsSettingsWindow })
                .min(by: { $0.manifest.name.localizedCompare($1.manifest.name) == .orderedAscending }) else {
            return
        }
        settingsNavigation.modelsPart = .installed
        settingsNavigation.focusedPluginId = plugin.id
        DispatchQueue.main.async {
            NSApp.windows.forEach { $0.makeFirstResponder(nil) }
        }
    }

    private func syncIndicatorPreview() {
        if selectedTab == .appearance {
            IndicatorPreviewSession.shared.start()
        } else {
            IndicatorPreviewSession.shared.stop()
        }
    }

    private func navigateToFileTranscriptionIfNeeded() {
        if fileTranscription.showFilePickerFromMenu {
            settingsNavigation.filesPart = .files
            selectedTab = .fileTranscription
        }
    }

    @ViewBuilder
    private func settingsDetail(for tab: SettingsTab) -> some View {
        switch Self.canonicalSidebarTab(for: tab) {
        case .home:
            #if DEBUG
            if ["indicator", "indicator-model-menu"].contains(AppConstants.screenshotState) {
                ScreenshotIndicatorShowcaseView()
            } else {
                OverviewHubView()
            }
            #else
            OverviewHubView()
            #endif
        case .general:
            GeneralSettingsView()
        case .appearance:
            AppearanceSettingsView()
        case .dictation:
            RecordingSettingsView()
        case .models:
            ModelsAndEnginesView()
        case .hotkeys:
            HotkeySettingsView()
        case .recorder:
            AudioRecorderView(viewModel: AudioRecorderViewModel.shared)
        case .fileTranscription:
            FilesHubView()
        case .history:
            HistoryHubView()
        case .dictionary:
            VocabularyHubView()
        case .workflows:
            WorkflowsSettingsView()
        case .advanced:
            AdvancedSettingsView()
        case .about:
            AboutHubView()
        case .plugin(let pluginId, let itemId):
            if let view = pluginManager.settingsSidebarView(pluginId: pluginId, itemId: itemId) {
                view
            } else {
                ContentUnavailableView(
                    String(localized: "Integration Unavailable"),
                    systemImage: "puzzlepiece.extension",
                    description: Text(String(localized: "Enable the integration to open this page."))
                )
            }
        default:
            OverviewHubView()
        }
    }
}

// MARK: - Unified Hub Wrappers

private struct OverviewHubView: View {
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared

    var body: some View {
        Group {
            switch settingsNavigation.overviewPart {
            case .overview:
                HomeSettingsView()
            case .statistics:
                StatisticsView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                StudioToolbarSegmentedControl(
                    selection: $settingsNavigation.overviewPart,
                    options: [
                        StudioSegmentOption(value: .overview, title: localizedAppText("Overview", de: "Übersicht", zh: "概览")),
                        StudioSegmentOption(value: .statistics, title: String(localized: "Statistics"))
                    ]
                )
            }
        }
    }
}

private struct HistoryHubView: View {
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared

    private var selectedSegment: Binding<Bool> {
        Binding(
            get: { settingsNavigation.historyPart == .recovery },
            set: { isRecovery in
                settingsNavigation.historyPart = isRecovery ? .recovery : .history
            }
        )
    }

    var body: some View {
        Group {
            if settingsNavigation.historyPart == .recovery {
                DictationRecoveryView()
            } else {
                HistorySettingsView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                StudioToolbarSegmentedControl(
                    selection: selectedSegment,
                    options: [
                        StudioSegmentOption(value: false, title: String(localized: "History & Sync")),
                        StudioSegmentOption(value: true, title: localizedAppText("Recovery", de: "Wiederherstellung", zh: "录音恢复"))
                    ]
                )
            }
        }
    }
}

private struct VocabularyHubView: View {
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared

    var body: some View {
        Group {
            switch settingsNavigation.vocabularyPart {
            case .dictionary:
                DictionarySettingsView()
            case .snippets:
                SnippetsSettingsView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                StudioToolbarSegmentedControl(
                    selection: $settingsNavigation.vocabularyPart,
                    options: [
                        StudioSegmentOption(value: .dictionary, title: String(localized: "Dictionary")),
                        StudioSegmentOption(value: .snippets, title: String(localized: "Snippets"))
                    ]
                )
            }
        }
    }
}

private struct FilesHubView: View {
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared

    var body: some View {
        Group {
            switch settingsNavigation.filesPart {
            case .files:
                FileTranscriptionView()
            case .speakers:
                SpeakersView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                StudioToolbarSegmentedControl(
                    selection: $settingsNavigation.filesPart,
                    options: [
                        StudioSegmentOption(value: .files, title: String(localized: "File Transcription")),
                        StudioSegmentOption(value: .speakers, title: String(localized: "speakers.page.title"))
                    ]
                )
            }
        }
    }
}

private struct AboutHubView: View {
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared

    var body: some View {
        Group {
            switch settingsNavigation.aboutPart {
            case .about:
                AboutSettingsView()
            case .license:
                #if APPSTORE
                PremiumSettingsView()
                #else
                LicenseSettingsView()
                #endif
            case .premium:
                PremiumSettingsView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                StudioToolbarSegmentedControl(
                    selection: $settingsNavigation.aboutPart,
                    options: aboutSegmentOptions
                )
            }
        }
    }

    private var aboutSegmentOptions: [StudioSegmentOption<AboutSettingsPart>] {
        #if APPSTORE
        return [
            StudioSegmentOption(value: .about, title: String(localized: "About")),
            StudioSegmentOption(value: .premium, title: localizedAppText("Premium", de: "Premium", zh: "会员"))
        ]
        #else
        return [
            StudioSegmentOption(value: .about, title: String(localized: "About")),
            StudioSegmentOption(value: .license, title: String(localized: "License")),
            StudioSegmentOption(value: .premium, title: localizedAppText("Premium", de: "Premium", zh: "会员"))
        ]
        #endif
    }
}

// MARK: - Sidebar Shells

@available(macOS 26, *)
private struct SettingsNativeSidebarShell<DetailContent: View>: View {
    @Binding var selectedTab: SettingsTab
    let pageTitle: String
    let sections: [SettingsDestinationSection]
    let detail: (SettingsTab) -> DetailContent

    @State private var sidebarSearchText = ""

    var body: some View {
        NavigationSplitView {
            SettingsSidebarList(
                selectedTab: $selectedTab,
                sidebarSearchText: sidebarSearchText,
                sections: sections
            )
            .navigationSplitViewColumnWidth(min: 230, ideal: 248, max: 290)
        } detail: {
            detail(selectedTab)
                .environment(\.usesUnifiedSettingsToolbar, true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .navigationTitle(pageTitle)
        }
        .navigationSplitViewStyle(.balanced)
        .searchable(
            text: $sidebarSearchText,
            placement: .sidebar,
            prompt: localizedAppText("Search Settings", de: "Einstellungen durchsuchen", zh: "搜索设置")
        )
    }
}

@available(macOS 15, *)
private struct SettingsModernShell: View {
    @Binding var selectedTab: SettingsTab
    let pageTitle: String
    let sections: [SettingsDestinationSection]
    let detail: (SettingsTab) -> AnyView

    @State private var sidebarSearchText = ""
    @State private var isSidebarVisible = true

    var body: some View {
        SettingsSplitView(
            selectedTab: $selectedTab,
            sidebarSearchText: $sidebarSearchText,
            sections: sections,
            isSidebarVisible: $isSidebarVisible,
            detail: { tab in
                AnyView(
                    detail(tab)
                        .environment(\.usesUnifiedSettingsToolbar, true)
                )
            }
        )
        .navigationTitle(pageTitle)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button(action: { isSidebarVisible.toggle() }) {
                    Image(systemName: "sidebar.leading")
                }
                .help(localizedAppText("Toggle Sidebar", de: "Seitenleiste ein-/ausblenden", zh: "切换侧边栏"))
                .accessibilityLabel(localizedAppText("Toggle Sidebar", de: "Seitenleiste ein-/ausblenden", zh: "切换侧边栏"))
            }
        }
    }
}

@available(macOS 15, *)
@MainActor
enum SettingsHostingControllerFactory {
    static func make<Content: View>(rootView: Content) -> NSHostingController<Content> {
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.sizingOptions = []
        return hostingController
    }
}

@available(macOS 15, *)
private struct SettingsSplitView: NSViewControllerRepresentable {
    @Binding var selectedTab: SettingsTab
    @Binding var sidebarSearchText: String
    let sections: [SettingsDestinationSection]
    @Binding var isSidebarVisible: Bool
    let detail: (SettingsTab) -> AnyView

    func makeNSViewController(context: Context) -> NSSplitViewController {
        let splitViewController = NSSplitViewController()
        splitViewController.splitView.dividerStyle = .thin

        let sidebarHostingController = SettingsHostingControllerFactory.make(
            rootView: SettingsSidebarContent(
                selectedTab: $selectedTab,
                sidebarSearchText: $sidebarSearchText,
                sections: sections
            )
        )
        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebarHostingController)
        sidebarItem.minimumThickness = 230
        sidebarItem.maximumThickness = 290
        sidebarItem.canCollapse = true
        sidebarItem.isCollapsed = !isSidebarVisible

        let detailHostingController = SettingsHostingControllerFactory.make(
            rootView: AnyView(
                detail(selectedTab)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            )
        )
        let detailItem = NSSplitViewItem(viewController: detailHostingController)

        splitViewController.addSplitViewItem(sidebarItem)
        splitViewController.addSplitViewItem(detailItem)

        context.coordinator.sidebarItem = sidebarItem
        context.coordinator.sidebarHostingController = sidebarHostingController
        context.coordinator.detailHostingController = detailHostingController
        context.coordinator.isSidebarVisible = $isSidebarVisible
        context.coordinator.observeCollapseState(of: sidebarItem)

        return splitViewController
    }

    func updateNSViewController(_ splitViewController: NSSplitViewController, context: Context) {
        context.coordinator.sidebarHostingController?.rootView = SettingsSidebarContent(
            selectedTab: $selectedTab,
            sidebarSearchText: $sidebarSearchText,
            sections: sections
        )
        context.coordinator.detailHostingController?.rootView = AnyView(
            detail(selectedTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        )
        context.coordinator.isSidebarVisible = $isSidebarVisible

        guard let sidebarItem = context.coordinator.sidebarItem else { return }
        let shouldBeCollapsed = !isSidebarVisible
        guard sidebarItem.isCollapsed != shouldBeCollapsed else { return }

        NSAnimationContext.runAnimationGroup { animationContext in
            animationContext.duration = 0.2
            animationContext.allowsImplicitAnimation = true
            sidebarItem.animator().isCollapsed = shouldBeCollapsed
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var sidebarItem: NSSplitViewItem?
        var sidebarHostingController: NSHostingController<SettingsSidebarContent>?
        var detailHostingController: NSHostingController<AnyView>?
        var isSidebarVisible: Binding<Bool>?
        private var collapseObservation: NSKeyValueObservation?

        func observeCollapseState(of sidebarItem: NSSplitViewItem) {
            let isSidebarVisible = isSidebarVisible
            collapseObservation = sidebarItem.observe(\.isCollapsed, options: [.new]) { _, change in
                guard let isCollapsed = change.newValue else { return }
                let shouldBeVisible = !isCollapsed
                if isSidebarVisible?.wrappedValue != shouldBeVisible {
                    isSidebarVisible?.wrappedValue = shouldBeVisible
                }
            }
        }
    }
}

private struct SettingsSidebarContent: View {
    @Binding var selectedTab: SettingsTab
    @Binding var sidebarSearchText: String
    let sections: [SettingsDestinationSection]

    var body: some View {
        VStack(spacing: 0) {
            SettingsSidebarSearchField(text: $sidebarSearchText)
            SettingsSidebarList(
                selectedTab: $selectedTab,
                sidebarSearchText: sidebarSearchText,
                sections: sections
            )
        }
    }
}

private struct SettingsSidebarList: View {
    @Binding var selectedTab: SettingsTab
    let sidebarSearchText: String
    let sections: [SettingsDestinationSection]

    private var filteredSections: [SettingsDestinationSection] {
        let query = sidebarSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return sections }

        return sections
            .map { section in
                SettingsDestinationSection(
                    id: section.id,
                    title: section.title,
                    destinations: section.destinations.filter { destination in
                        destination.title.localizedCaseInsensitiveContains(query)
                            || destination.searchKeywords.contains { $0.localizedCaseInsensitiveContains(query) }
                    }
                )
            }
            .filter { !$0.destinations.isEmpty }
    }

    var body: some View {
        ScrollViewReader { proxy in
            List(selection: $selectedTab) {
                ForEach(filteredSections) { section in
                    if let headerTitle = section.title {
                        Section {
                            ForEach(section.destinations) { destination in
                                SettingsSidebarRow(
                                    destination: destination,
                                    isSelected: destination.tab == selectedTab
                                )
                                .tag(destination.tab)
                                .id(destination.tab)
                            }
                        } header: {
                            Text(headerTitle)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Section {
                            ForEach(section.destinations) { destination in
                                SettingsSidebarRow(
                                    destination: destination,
                                    isSelected: destination.tab == selectedTab
                                )
                                .tag(destination.tab)
                                .id(destination.tab)
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                SettingsSidebarModelFooter(selectedTab: $selectedTab)
            }
            .onChange(of: selectedTab) { _, tab in
                proxy.scrollTo(tab)
            }
        }
        .id(sidebarSearchText)
    }
}

/// Persistent compact active-engine & shortcut pill pinned to the bottom of the sidebar.
private struct SettingsSidebarModelFooter: View {
    @Binding var selectedTab: SettingsTab
    @ObservedObject private var modelManager = ServiceContainer.shared.modelManagerService
    @ObservedObject private var dictation = DictationViewModel.shared
    @ObservedObject private var pluginManager = PluginManager.shared
    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme

    private var activeEngineName: String {
        modelManager.activeEngineName ?? localizedAppText("No Engine", de: "Keine Engine", zh: "未选择引擎")
    }

    private var activeModelLabel: String {
        if let providerId = modelManager.selectedProviderId,
           let engine = pluginManager.transcriptionEngine(for: providerId),
           let selectedId = engine.selectedModelId,
           let model = engine.transcriptionModels.first(where: { $0.id == selectedId }) {
            return model.displayName
        }
        return modelManager.activeModelName ?? localizedAppText("Setup Required", de: "Einrichtung nötig", zh: "需要配置模型")
    }

    private var primaryShortcut: String {
        let _ = dictation.hotkeyLabelsVersion
        if let shortcut = DictationSettingsHandler.loadHotkeyLabels(for: .hybrid).first { return shortcut }
        if let shortcut = DictationSettingsHandler.loadHotkeyLabels(for: .pushToTalk).first { return shortcut }
        if let shortcut = DictationSettingsHandler.loadHotkeyLabels(for: .toggle).first { return shortcut }
        return ""
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
                .opacity(0.45)

            Button {
                if let providerId = modelManager.selectedProviderId,
                   let plugin = pluginManager.installedTranscriptionPlugin(for: providerId) {
                    SettingsNavigationCoordinator.shared.focusedPluginId = plugin.id
                }
                SettingsNavigationCoordinator.shared.modelsPart = .installed
                selectedTab = .models
            } label: {
                HStack(spacing: 9) {
                    if modelManager.isDictationModelLoading {
                        ProgressView()
                            .controlSize(.mini)
                            .scaleEffect(0.75)
                            .frame(width: 9, height: 9)
                    } else {
                        Circle()
                            .fill(modelManager.isModelReady ? Color.green : Color.orange)
                            .frame(width: 7.5, height: 7.5)
                            .shadow(
                                color: (modelManager.isModelReady ? Color.green : Color.orange).opacity(0.55),
                                radius: 3
                            )
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(activeModelLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        Text(activeEngineName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            isHovered
                                ? Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.06)
                                : Color.primary.opacity(colorScheme == .dark ? 0.045 : 0.03)
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.07), lineWidth: 0.5)
                }
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .help(localizedAppText("Manage Models & Engines", de: "Modelle & Engines verwalten", zh: "管理模型与引擎"))
            .accessibilityLabel("\(activeModelLabel), \(activeEngineName)")
        }
    }
}

private struct SettingsSidebarSearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(
                localizedAppText("Search Settings", de: "Einstellungen durchsuchen", zh: "搜索设置"),
                text: $text
            )
            .textFieldStyle(.plain)

            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(localizedAppText("Clear Search", de: "Suche löschen", zh: "清除搜索"))
                .accessibilityLabel(localizedAppText("Clear Search", de: "Suche löschen", zh: "清除搜索"))
            }
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: SettingsLayoutMetrics.compactCornerRadius)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .padding(EdgeInsets(top: 8, leading: 8, bottom: 4, trailing: 8))
    }
}

private struct SettingsSidebarShell<DetailContent: View>: View {
    @Binding var selectedTab: SettingsTab
    let pageTitle: String
    let sections: [SettingsDestinationSection]
    let detail: (SettingsTab) -> DetailContent

    @State private var isSidebarVisible = true
    @State private var sidebarSearchText = ""

    var body: some View {
        HStack(spacing: 0) {
            if isSidebarVisible {
                SettingsSidebarContent(
                    selectedTab: $selectedTab,
                    sidebarSearchText: $sidebarSearchText,
                    sections: sections
                )
                .frame(width: 240)

                Divider()
            }

            detail(selectedTab)
                .environment(\.usesUnifiedSettingsToolbar, true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .navigationTitle(pageTitle)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button(action: toggleSidebar) {
                    Image(systemName: "sidebar.leading")
                }
                .help(localizedAppText("Toggle Sidebar", de: "Seitenleiste ein-/ausblenden", zh: "切换侧边栏"))
                .accessibilityLabel(localizedAppText("Toggle Sidebar", de: "Seitenleiste ein-/ausblenden", zh: "切换侧边栏"))
            }
        }
    }

    private func toggleSidebar() {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            context.allowsImplicitAnimation = false
            withAnimation(nil) {
                isSidebarVisible.toggle()
            }
        }
    }
}

private struct SettingsSidebarRow: View {
    let destination: SettingsDestination
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 9) {
            StudioSidebarIcon(
                systemName: destination.systemImage,
                tone: destination.iconTone,
                size: 20
            )

            Text(destination.title)
                .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 6)

            if let dot = destination.statusDot {
                Circle()
                    .fill(dot.color)
                    .frame(width: 6.5, height: 6.5)
                    .accessibilityHidden(true)
            }

            if let badge = destination.badge {
                SettingsSidebarBadge(count: badge)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .modifier(SettingsSidebarRowStatus(status: accessibilityStatus))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var accessibilityStatus: String {
        var parts: [String] = []
        if let badge = destination.badge {
            parts.append(localizedAppText(
                "\(badge) items",
                de: "\(badge) Einträge",
                ja: "\(badge)件",
                zh: "\(badge) 项"
            ))
        }
        if destination.statusDot == .warning {
            parts.append(localizedAppText("Needs setup", de: "Einrichtung nötig", zh: "需要配置"))
        } else if destination.statusDot == .error {
            parts.append(localizedAppText("Attention required", de: "Aktion erforderlich", zh: "需要授权"))
        }
        return parts.joined(separator: ", ")
    }
}

private struct SettingsSidebarRowStatus: ViewModifier {
    let status: String

    @ViewBuilder
    func body(content: Content) -> some View {
        if status.isEmpty {
            content
        } else {
            content.accessibilityValue(status)
        }
    }
}

private struct SettingsSidebarBadge: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.tertiary, in: Capsule())
            .foregroundStyle(.secondary)
    }
}

// MARK: - Dictation & Audio Settings

struct RecordingSettingsView: View {
    @ObservedObject private var dictation = DictationViewModel.shared
    @ObservedObject private var settings = SettingsViewModel.shared
    @ObservedObject private var audioDevice = ServiceContainer.shared.audioDeviceService
    @ObservedObject private var pluginManager = PluginManager.shared
    @ObservedObject private var modelManager = ServiceContainer.shared.modelManagerService
    @ObservedObject private var workflowService = ServiceContainer.shared.workflowService
    @ObservedObject private var speechFeedbackService = ServiceContainer.shared.speechFeedbackService
    @ObservedObject private var settingsNavigation = SettingsNavigationCoordinator.shared
    @State private var customSounds: [String] = SoundChoice.installedCustomSounds()
    @State private var draggedInputDevicePriorityItem: AudioInputDevicePriorityItem?
    @AppStorage(UserDefaultsKeys.airPodsInstantStartEnabled) private var bluetoothInstantStartEnabled = false
    @AppStorage(UserDefaultsKeys.microphonePrerollEnabled) private var microphonePrerollEnabled = false
    @AppStorage(UserDefaultsKeys.transcriptionNumberNormalizationEnabled) private var numberNormalizationEnabled = true
    @AppStorage(UserDefaultsKeys.greetingCommaRemovalEnabled) private var greetingCommaRemovalEnabled = true
    @AppStorage(UserDefaultsKeys.greetingLineBreaksEnabled)
    private var greetingLineBreaksEnabled = GreetingLineBreaker.isEnabledByDefault
    @AppStorage(UserDefaultsKeys.transcriptionNumberNormalizationMinimumValue)
    private var numberNormalizationMinimumValue = TranscriptionNormalizationService.defaultNumberNormalizationMinimumValue
    private let soundService = ServiceContainer.shared.soundService
    private let audioRecordingService = ServiceContainer.shared.audioRecordingService

    private var needsPermissions: Bool {
#if APPSTORE
        dictation.needsMicPermission || dictation.needsAccessibilityPermission
            || dictation.needsInputMonitoringPermission
#else
        dictation.needsMicPermission || dictation.needsAccessibilityPermission
#endif
    }

    private var usesBluetoothInput: Bool {
        let selection = audioDevice.resolvedRecordingInputSelection()
        return selection.usesBluetoothTransport
    }

    private func transcriptionAuthNotice(for engines: [TranscriptionEnginePlugin]) -> String? {
        engines
            .map { modelManager.transcriptionAuthStatus(for: $0) }
            .first { !$0.isAvailable }?
            .unavailableReason
    }

    private var unavailableSavedEngineNotice: String? {
        guard let savedEngine = modelManager.unavailableSavedEngine else { return nil }
        return DefaultEngineChoice.unavailableSavedEngineNotice(
            savedEngineName: savedEngine.displayName,
            fallbackEngineName: modelManager.defaultEngine?.providerDisplayName
        )
    }

    @ViewBuilder
    private var unavailableSavedEngineLabel: some View {
        if let notice = unavailableSavedEngineNotice {
            Label(notice, systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private func enginePickerLabel(for engine: TranscriptionEnginePlugin) -> some View {
        let authStatus = modelManager.transcriptionAuthStatus(for: engine)
        EngineNameLabel(
            engine: engine,
            note: !authStatus.isAvailable
                ? String(localized: "unavailable")
                : (!engine.isConfigured ? String(localized: "not ready") : nil)
        )
    }

    private var inputDeviceSelectionBinding: Binding<String?> {
        Binding(
            get: { audioDevice.selectedDeviceUID },
            set: { newValue in
                if let newValue {
                    audioDevice.selectInputDeviceAsPrimary(newValue)
                } else {
                    audioDevice.clearInputDevicePriorityList()
                }
            }
        )
    }

    @ViewBuilder
    private var microphonePriorityEditor: some View {
        if shouldShowMicrophonePriorityList {
            LabeledContent(String(localized: "Microphone Priority")) {
                VStack(alignment: .trailing, spacing: 6) {
                    microphonePriorityList
                        .frame(maxWidth: 560, alignment: .leading)

                    microphonePriorityAddMenu
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            HStack {
                Spacer()
                microphonePriorityAddMenu
            }
        }
    }

    private var shouldShowMicrophonePriorityList: Bool {
        let priorityList = audioDevice.inputDevicePriorityList
        guard priorityList.count == 1, let item = priorityList.first else {
            return priorityList.count > 1
        }

        return !audioDevice.isInputDevicePriorityItemAvailable(item)
    }

    @ViewBuilder
    private var microphonePriorityList: some View {
        if !audioDevice.inputDevicePriorityList.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(audioDevice.inputDevicePriorityList.enumerated()), id: \.element.id) { index, item in
                    microphonePriorityRow(index: index, item: item)
                        .onDrag {
                            draggedInputDevicePriorityItem = item
                            return NSItemProvider(object: item.uid as NSString)
                        }
                        .onDrop(
                            of: ["public.text"],
                            delegate: MicrophonePriorityDropDelegate(
                                item: item,
                                audioDevice: audioDevice,
                                draggedItem: $draggedInputDevicePriorityItem
                            )
                        )

                    if index < audioDevice.inputDevicePriorityList.count - 1 {
                        Divider()
                            .padding(.leading, 40)
                    }
                }
            }
        }
    }

    private var microphonePriorityAddMenu: some View {
        Menu {
            if audioDevice.inputDevicePriorityCandidates.isEmpty {
                Text(String(localized: "No more microphones"))
            } else {
                ForEach(audioDevice.inputDevicePriorityCandidates) { device in
                    Button(audioDevice.displayName(for: device)) {
                        audioDevice.addInputDeviceToPriorityList(device)
                    }
                }
            }
        } label: {
            Label(String(localized: "Add Microphone"), systemImage: "plus")
                .font(.callout)
        }
        .menuStyle(.borderlessButton)
        .controlSize(.small)
        .help(String(localized: "Add Microphone"))
    }

    private func microphonePriorityRow(index: Int, item: AudioInputDevicePriorityItem) -> some View {
        let isAvailable = audioDevice.isInputDevicePriorityItemAvailable(item)
        let canMoveUp = index > 0
        let canMoveDown = index < audioDevice.inputDevicePriorityList.count - 1

        let deviceName = audioDevice.displayName(for: item)

        return HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 12)
                .accessibilityHidden(true)

            HStack(spacing: 8) {
                Text("\(index + 1).")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 20, alignment: .trailing)

                Text(deviceName)
                    .font(.callout)
                    .lineLimit(1)
                    .truncationMode(.middle)

                if !isAvailable {
                    Text(String(localized: "Disconnected"))
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(deviceName)
            .accessibilityValue(microphonePriorityAccessibilityValue(index: index, isAvailable: isAvailable))
            .accessibilityAddTraits(.isStaticText)

            Spacer(minLength: 8)

            Button {
                audioDevice.removeInputDevicePriorityItem(item)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .font(.system(size: 13))
            .help(String(localized: "Remove microphone"))
            .accessibilityLabel(localizedAppText(
                "Remove \(deviceName)",
                de: "\(deviceName) entfernen",
                ja: "\(deviceName)を削除",
                zh: "移除\(deviceName)",
                es: "Quitar \(deviceName)",
                ru: "Удалить «\(deviceName)»"
            ))
        }
        .padding(.vertical, 3)
        .frame(minHeight: 24)
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                moveMicrophonePriorityItemUp(item)
            } label: {
                Label(String(localized: "Move Up"), systemImage: "chevron.up")
            }
            .disabled(!canMoveUp)

            Button {
                moveMicrophonePriorityItemDown(item)
            } label: {
                Label(String(localized: "Move Down"), systemImage: "chevron.down")
            }
            .disabled(!canMoveDown)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(deviceName)
        .modifier(MicrophonePriorityAccessibilityActions(
            canMoveUp: canMoveUp,
            canMoveDown: canMoveDown,
            moveUp: { moveMicrophonePriorityItemUp(item) },
            moveDown: { moveMicrophonePriorityItemDown(item) }
        ))
    }

    private func microphonePriorityAccessibilityValue(index: Int, isAvailable: Bool) -> String {
        let position = localizedAppText(
            "Priority \(index + 1) of \(audioDevice.inputDevicePriorityList.count)",
            de: "Priorität \(index + 1) von \(audioDevice.inputDevicePriorityList.count)",
            ja: "優先順位 \(index + 1)/\(audioDevice.inputDevicePriorityList.count)",
            zh: "优先级 \(index + 1)/\(audioDevice.inputDevicePriorityList.count)",
            es: "Prioridad \(index + 1) de \(audioDevice.inputDevicePriorityList.count)",
            ru: "Приоритет: \(index + 1) из \(audioDevice.inputDevicePriorityList.count)"
        )
        guard !isAvailable else { return position }
        return "\(position), \(String(localized: "Disconnected"))"
    }

    private func moveMicrophonePriorityItemUp(_ item: AudioInputDevicePriorityItem) {
        guard let index = audioDevice.inputDevicePriorityList.firstIndex(of: item),
              index > 0 else { return }

        audioDevice.moveInputDevicePriorityItems(from: IndexSet(integer: index), to: index - 1)
    }

    private func moveMicrophonePriorityItemDown(_ item: AudioInputDevicePriorityItem) {
        guard let index = audioDevice.inputDevicePriorityList.firstIndex(of: item),
              index < audioDevice.inputDevicePriorityList.count - 1 else { return }

        audioDevice.moveInputDevicePriorityItems(from: IndexSet(integer: index), to: index + 2)
    }

    private func openActiveEngineModels() {
        let pluginId = modelManager.selectedProviderId.flatMap {
            pluginManager.installedTranscriptionPlugin(for: $0)?.id
        }
        settingsNavigation.openModels(focusedPluginId: pluginId)
    }

    var body: some View {
        Form {
            switch settingsNavigation.dictationPart {
            case .voiceAndMic:
                voiceAndMicSections
            case .soundAndMute:
                soundAndMuteSections
            case .formatting:
                formattingAndInputSections
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 500, minHeight: 300)
        .toolbar {
            ToolbarItem(placement: .principal) {
                StudioToolbarSegmentedControl(
                    selection: $settingsNavigation.dictationPart,
                    options: [
                        StudioSegmentOption(value: .voiceAndMic, title: localizedAppText("Voice & Mic", de: "Sprache & Mikrofon", zh: "语音与麦克风")),
                        StudioSegmentOption(value: .soundAndMute, title: localizedAppText("Sound & Mute", de: "Ton & Stumm", zh: "声音与静音")),
                        StudioSegmentOption(value: .formatting, title: localizedAppText("Formatting", de: "Formatierung", zh: "文本与行为"))
                    ]
                )
            }
        }
        .onAppear {
            modelManager.restoreProviderSelection()
            customSounds = SoundChoice.installedCustomSounds()
        }
    }

    // MARK: - Voice & Mic Tab

    @ViewBuilder
    private var voiceAndMicSections: some View {
        if needsPermissions {
            PermissionsBanner(dictation: dictation)
        }

        Section {
            let engines = pluginManager.transcriptionEngines
            if engines.isEmpty {
                HStack {
                    Text(String(localized: "No transcription engines installed."))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(localizedAppText("Browse Engines…", de: "Engines entdecken…", zh: "安装引擎…")) {
                        settingsNavigation.navigate(to: .integrations)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                unavailableSavedEngineLabel
            } else {
                Picker(String(localized: "Default Engine"), selection: Binding(
                    get: { modelManager.selectedProviderId },
                    set: { newValue in
                        if let newValue { modelManager.selectProvider(newValue) }
                    }
                )) {
                    Text(String(localized: "None")).tag(nil as String?)
                    Divider()
                    ForEach(engines, id: \.providerId) { engine in
                        enginePickerLabel(for: engine)
                            .tag(engine.providerId as String?)
                            .disabled(!modelManager.canUseForTranscription(engine))
                    }
                }
                .disabled(pluginManager.selectionPolicy.enforcesTranscription)
                .managedLockAccessibilityHint(
                    isLocked: pluginManager.selectionPolicy.enforcesTranscription,
                    reason: pluginManager.enforcedTranscriptionResolution?.unavailableReason
                )

                if let enforced = pluginManager.enforcedTranscriptionResolution {
                    ManagedByOrganizationLabel(text: enforced.unavailableReason ?? String(localized: "Managed by your organization."))
                }

                unavailableSavedEngineLabel

                if let notice = transcriptionAuthNotice(for: engines) {
                    Label(notice, systemImage: "key")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let providerId = modelManager.selectedProviderId,
                   let engine = pluginManager.transcriptionEngine(for: providerId),
                   modelManager.canUseForTranscription(engine) {
                    let models = engine.transcriptionModels
                    if models.count > 1 {
                        Picker(String(localized: "Model"), selection: Binding(
                            get: { engine.selectedModelId },
                            set: { if let id = $0 { modelManager.selectModel(id, of: providerId) } }
                        )) {
                            ForEach(models, id: \.id) { model in
                                Text(model.displayName).tag(model.id as String?)
                            }
                        }
                        .disabled(pluginManager.selectionPolicy.enforcesTranscription)
                        .managedLockAccessibilityHint(
                            isLocked: pluginManager.selectionPolicy.enforcesTranscription,
                            reason: pluginManager.enforcedTranscriptionResolution?.unavailableReason
                        )
                    }
                }

                HStack(spacing: 10) {
                    StudioStatusPill(
                        text: modelManager.isModelReady
                            ? localizedAppText("Model Ready", de: "Modell bereit", zh: "模型已就绪")
                            : localizedAppText("Model Not Loaded", de: "Modell nicht geladen", zh: "模型未就绪"),
                        style: modelManager.isModelReady ? .ready : .warning
                    )

                    Spacer()

                    Button {
                        openActiveEngineModels()
                    } label: {
                        Label(
                            localizedAppText("Manage & Download Models…", de: "Modelle verwalten & laden…", zh: "管理与下载模型…"),
                            systemImage: "arrow.down.circle"
                        )
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        } header: {
            Text(localizedAppText("Speech Engine", de: "Sprach-Engine", zh: "语音引擎与模型"))
        }

        Section(String(localized: "Spoken Language")) {
            LanguageSelectionEditor(
                selection: $settings.languageSelection,
                availableLanguages: settings.availableLanguages,
                hintBehavior: LanguageSelectionHintBehavior(engine: settings.activeTranscriptionEngine),
                autoDetectionBehavior: LanguageAutoDetectionBehavior(engine: settings.activeTranscriptionEngine)
            )

            Text(String(localized: "Controls push-to-talk dictation, workflows that inherit the global spoken language, and CLI/API defaults when they use app defaults. Recorder and Recovery have separate language settings."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        Section(String(localized: "Microphone")) {
            Picker(String(localized: "Input Device"), selection: inputDeviceSelectionBinding) {
                Text(String(localized: "System Default")).tag(nil as String?)
                Divider()
                ForEach(audioDevice.inputDevices) { device in
                    Text(audioDevice.displayName(for: device)).tag(device.uid as String?)
                }
            }

            microphonePriorityEditor

            if usesBluetoothInput {
                Toggle(
                    String(localized: "Faster Bluetooth start"),
                    isOn: $bluetoothInstantStartEnabled
                )
                .onChange(of: bluetoothInstantStartEnabled) { _, _ in
                    audioRecordingService.handleBluetoothInstantStartPreferenceChange()
                }

                Text(String(localized: "Keeps the Bluetooth microphone active between dictations. Audio between dictations is discarded. This shows the orange microphone indicator, uses more battery, and keeps headset audio in call-quality mode."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Toggle(
                    String(localized: "Start speaking right away"),
                    isOn: $microphonePrerollEnabled
                )
                .onChange(of: microphonePrerollEnabled) { _, _ in
                    audioRecordingService.handleMicrophonePrerollPreferenceChange()
                }

                Text(String(localized: "Keeps the microphone running between dictations and holds the last half second of audio in memory only, so your first words are not cut off. Nothing is saved, sent, or processed until you start dictating. The orange microphone indicator stays on while this is enabled."))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(String(localized: "On Macs where the built-in microphone needs voice processing, it cannot stay active between dictations. This setting has no effect there; choose another microphone to use it."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let message = audioDevice.selectedDeviceStatusMessage {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .font(.caption)
            }

            Picker(selection: $dictation.microphoneGainMode) {
                ForEach(MicrophoneGainMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            } label: {
                SettingsInfoLabel(
                    title: localizedAppText(
                        "Microphone gain",
                        de: "Mikrofonverstärkung",
                        es: "Ganancia del micrófono",
                        ru: "Усиление микрофона"
                    ),
                    info: localizedAppText(
                        "Raises the microphone level before the level meter, the live preview and transcription. Automatic (Whisper Mode) lifts quiet speech on its own. Manual adds a fixed boost; a limiter keeps loud sounds from clipping. Louder settings also raise room noise. Use Test Microphone to check the level.",
                        de: "Hebt den Mikrofonpegel vor Pegelanzeige, Live-Vorschau und Transkription an. Automatisch (Whisper-Modus) hebt leise Sprache selbstständig an. Manuell verstärkt um einen festen Wert; ein Limiter verhindert Übersteuerung bei lauten Geräuschen. Höhere Werte verstärken auch Umgebungsgeräusche. Mit „Mikrofon testen“ lässt sich der Pegel prüfen.",
                        es: "Sube el nivel del micrófono antes del medidor de nivel, la vista previa en vivo y la transcripción. Automático (modo Whisper) sube la voz baja por sí solo. Manual aplica un aumento fijo; un limitador evita que los sonidos fuertes saturen. Los valores altos también suben el ruido de la sala. Usa Probar micrófono para comprobar el nivel.",
                        ru: "Усиливает сигнал микрофона до того, как он попадёт на индикатор уровня, в предпросмотр и на расшифровку. В режиме «Авто (режим шёпота)» тихая речь усиливается автоматически. В ручном режиме усиление фиксированное, а ограничитель защищает громкие звуки от искажений. Чем выше усиление, тем заметнее фоновый шум. Чтобы проверить уровень сигнала, нажмите «Проверить микрофон»."
                    )
                )
            }

            if dictation.microphoneGainMode == .manual {
                LabeledContent(localizedAppText("Boost", de: "Verstärkung", es: "Aumento", ru: "Усиление")) {
                    HStack(spacing: 8) {
                        Slider(
                            value: $dictation.microphoneManualGainDB,
                            in: MicrophoneGainSetting.manualGainRangeDB,
                            step: 1
                        )
                        .accessibilityLabel(localizedAppText(
                            "Microphone boost",
                            de: "Mikrofonverstärkung",
                            es: "Aumento del micrófono",
                            ru: "Усиление микрофона"
                        ))
                        .accessibilityValue(MicrophoneGainSetting.formattedGainDB(dictation.microphoneManualGainDB))

                        Text(MicrophoneGainSetting.formattedGainDB(dictation.microphoneManualGainDB))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 48, alignment: .trailing)
                            .accessibilityHidden(true)
                    }
                }
            }

            HStack(spacing: 12) {
                Button(audioDevice.isPreviewActive
                    ? String(localized: "Stop Preview")
                    : String(localized: "Test Microphone")
                ) {
                    if audioDevice.isPreviewActive {
                        audioDevice.stopPreview()
                    } else {
                        audioDevice.startPreview()
                    }
                }
                .disabled(!audioDevice.isPreviewActive && dictation.needsMicPermission)

                if audioDevice.isPreviewActive {
                    HStack(spacing: 8) {
                        SiriWaveView(source: .input(audioDevice.previewAudioLevel))
                            .frame(width: 72, height: 22)
                            .padding(.horizontal, 6)
                            .background(.black.opacity(0.85), in: Capsule())
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(SiriWaveView.levelAccessibilityLabel)
                    .accessibilityValue(SiriWaveView.levelAccessibilityValue(audioDevice.previewAudioLevel))
                    .accessibilityAddTraits([.isStaticText, .updatesFrequently])
                }

                Spacer()
            }

            if let error = audioDevice.previewError {
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
            }

            if let name = audioDevice.disconnectedDeviceName {
                Label(
                    String(localized: "Microphone disconnected. Falling back to system default."),
                    systemImage: "exclamationmark.triangle"
                )
                .foregroundStyle(.orange)
                .font(.caption)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                        if audioDevice.disconnectedDeviceName == name {
                            audioDevice.disconnectedDeviceName = nil
                        }
                    }
                }
            }
        }
    }

    // MARK: - Sound & Mute Tab

    @ViewBuilder
    private var soundAndMuteSections: some View {
        Section(String(localized: "Audio Ducking")) {
            Toggle(String(localized: "Reduce system volume during recording"), isOn: $dictation.audioDuckingEnabled)

            if dictation.audioDuckingEnabled {
                LabeledContent {
                    HStack(spacing: 10) {
                        Image(systemName: "speaker.slash")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Slider(value: $dictation.audioDuckingLevel, in: 0...0.5, step: 0.05)
                            .frame(maxWidth: 220)
                            .accessibilityLabel(localizedAppText(
                                "Volume during recording",
                                de: "Lautstärke während der Aufnahme",
                                ja: "録音中の音量",
                                zh: "录音期间的音量"
                            ))
                            .accessibilityValue(
                                dictation.audioDuckingLevel.formatted(.percent.precision(.fractionLength(0)))
                            )
                        Image(systemName: "speaker.wave.2")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)

                        Text(dictation.audioDuckingLevel == 0
                            ? localizedAppText("Muted (0%)", de: "Stumm (0%)", zh: "完全静音 (0%)")
                            : dictation.audioDuckingLevel.formatted(.percent.precision(.fractionLength(0))))
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(dictation.audioDuckingLevel == 0 ? Color.accentColor : .secondary)
                            .frame(minWidth: 74, alignment: .trailing)
                    }
                } label: {
                    Text(localizedAppText("Recording volume", de: "Aufnahmelautstärke", zh: "录音时系统音量"))
                }

                HStack(spacing: 8) {
                    Text(localizedAppText("Presets", de: "Vorlagen", zh: "快捷预设"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    duckingPresetButton(
                        title: localizedAppText("Mute (0%)", de: "Stumm (0%)", zh: "完全静音 0%"),
                        value: 0.0
                    )
                    duckingPresetButton(title: "15%", value: 0.15)
                    duckingPresetButton(title: "30%", value: 0.30)
                }

                Text(String(localized: "Percentage of your current volume to use during recording. 0% mutes completely."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        Section(String(localized: "Media Pause")) {
            Toggle(String(localized: "Pause media playback during recording"), isOn: $dictation.mediaPauseEnabled)

            Text(String(localized: "Automatically pauses music and videos while recording and resumes when done. Uses macOS system media controls - may not work with all apps."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        Section(String(localized: "Sound")) {
            Toggle(String(localized: "Play sound feedback"), isOn: $dictation.soundFeedbackEnabled)

            if dictation.soundFeedbackEnabled {
                LabeledContent(String(localized: "Volume", comment: "Label of the sound cue volume slider in Settings › Sound.")) {
                    HStack {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Slider(value: $dictation.soundFeedbackVolume, in: 0...1) { isEditing in
                            if !isEditing {
                                soundService.play(.recordingStarted, enabled: true)
                            }
                        }
                        .accessibilityLabel(String(
                            localized: "Sound feedback volume",
                            comment: "Accessibility label of the sound cue volume slider in Settings › Sound."
                        ))
                        .accessibilityValue(
                            dictation.soundFeedbackVolume.formatted(.percent.precision(.fractionLength(0)))
                        )
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }
                SoundEventPicker(event: .recordingStarted, soundService: soundService, customSounds: $customSounds)
                SoundEventPicker(event: .transcriptionSuccess, soundService: soundService, customSounds: $customSounds)
                SoundEventPicker(event: .error, soundService: soundService, customSounds: $customSounds)
            }

            Text(String(localized: "Plays a sound when recording starts and when transcription completes."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func duckingPresetButton(title: String, value: Double) -> some View {
        let isSelected = abs(dictation.audioDuckingLevel - value) < 0.01
        return Button(title) {
            dictation.audioDuckingLevel = value
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .tint(isSelected ? .accentColor : nil)
    }

    // MARK: - Formatting & Behavior Tab

    @ViewBuilder
    private var formattingAndInputSections: some View {
        Section(localizedAppText("Recording Behavior", de: "Aufnahmeverhalten", zh: "录音行为")) {
            Toggle(
                String(localized: "Stop recording after silence"),
                isOn: $dictation.toggleSilenceStopEnabled
            )

            if dictation.toggleSilenceStopEnabled {
                SilenceDurationField(duration: $dictation.toggleSilenceStopDuration)
            }

            Text(String(localized: "Ends a toggle dictation once you stay silent for the chosen duration, then transcribes and inserts it as usual. The indicator counts down before it stops; keep talking to continue recording. It never stops before you start speaking. Push-to-talk and holding the Hybrid shortcut are not affected."))
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker(selection: $dictation.cancellationBehavior) {
                ForEach(CancellationBehavior.allCases, id: \.self) { behavior in
                    Text(behavior.title).tag(behavior)
                }
            } label: {
#if APPSTORE
                SettingsInfoLabel(
                    title: String(localized: "Cancellation behavior"),
                    info: localizedAppText(
                        "Double: press Esc twice to cancel. Single: press Esc once. Both show a cancellation banner for 1.5 seconds. Instant: press Esc once without a banner. Disabled: Esc never cancels. Applies to recording and processing. Esc always reaches the active app as well. In other apps, it needs Input Monitoring.",
                        de: "Doppelt: Esc zweimal drücken, um abzubrechen. Einfach: Esc einmal drücken. Beide zeigen 1,5 Sekunden lang einen Abbruch-Hinweis. Sofort: Esc einmal drücken, ohne Hinweis. Deaktiviert: Esc bricht nie ab. Gilt für Aufnahme und Verarbeitung. Esc erreicht immer auch die aktive App. In anderen Apps ist dafür Eingabeüberwachung nötig."
                    )
                )
#else
                SettingsInfoLabel(
                    title: String(localized: "Cancellation behavior"),
                    info: String(localized: "Double: press Esc twice to cancel. Single: press Esc once. Both show a cancellation banner for 1.5 seconds. Instant: press Esc once without a banner. Disabled: Esc never cancels and passes through to the app. Applies to recording and processing.")
                )
#endif
            }

            Toggle(isOn: $dictation.transcribeShortQuietClipsAggressively) {
                SettingsInfoLabel(
                    title: String(localized: "Transcribe short / quiet clips more aggressively"),
                    info: String(localized: "Still discards accidental ultra-short taps, but keeps more very short or quiet recordings instead of classifying them as no speech.")
                )
            }

#if !APPSTORE
            Toggle(isOn: $dictation.liveFieldTranscriptEnabled) {
                SettingsInfoLabel(
                    title: String(localized: "Show live transcript in the active text field"),
                    info: String(localized: "Works in standard macOS text fields, such as in Notes and TextEdit. Text fields on web pages, Microsoft Office, Electron apps and terminals ignore live updates and receive the transcript when you stop. When TypeWhisper can read the field focused at the start of the recording, that field stays the final insertion target, also in apps that require paste. Otherwise, the transcript goes to the field focused when you stop. If the start field can no longer be restored safely, the final transcript remains in Recent Transcriptions.")
                )
            }
#endif

            LabeledContent {
                HStack(spacing: 8) {
                    if workflowService.shortTranscriptionMinimumWords > 0 {
                        Text(localizedAppText("under", de: "unter"))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }

                    TextField(
                        "",
                        value: $workflowService.shortTranscriptionMinimumWords,
                        format: .number
                    )
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 44)
                    .multilineTextAlignment(.trailing)
                    .accessibilityLabel(localizedAppText("Minimum words", de: "Mindestanzahl Wörter"))

                    Text(workflowService.shortTranscriptionMinimumWords == 0
                         ? localizedAppText("Off", de: "Aus")
                         : localizedAppText("words", de: "Wörtern"))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .fixedSize(horizontal: true, vertical: false)
            } label: {
                SettingsInfoLabel(
                    title: localizedAppText(
                        "Skip AI post-processing",
                        de: "KI-Nachbearbeitung überspringen"
                    ),
                    info: localizedAppText(
                        "For short dictations, the matched workflow still controls output and actions, but the AI enhancement step is skipped. Values are limited to 0-50 words; 0 disables the skip.",
                        de: "Bei kurzen Diktaten steuert der erkannte Workflow weiterhin Ausgabe und Aktionen, aber die KI-Nachbearbeitung wird übersprungen. Werte sind auf 0-50 Wörter begrenzt; 0 deaktiviert das Überspringen."
                    )
                )
            }

            if speechFeedbackService.hasAvailableProviders {
                Toggle(isOn: $dictation.spokenFeedbackEnabled) {
                    SettingsInfoLabel(
                        title: String(localized: "Spoken feedback"),
                        info: String(localized: "Reads back the final transcribed text after each dictation using the selected speech provider. Recording, error, and prompt announcements are only spoken through VoiceOver accessibility announcements.")
                    )
                }

                if dictation.spokenFeedbackEnabled {
                    let providerSelection = Binding(
                        get: { speechFeedbackService.effectiveProviderId ?? speechFeedbackService.selectedProviderId },
                        set: { speechFeedbackService.selectedProviderId = $0 }
                    )

                    Picker(String(localized: "Speech Provider"), selection: providerSelection) {
                        ForEach(speechFeedbackService.availableProviders, id: \.id) { provider in
                            Text(provider.displayName).tag(provider.id)
                        }
                    }

                    if let summary = speechFeedbackService.currentSettingsSummary {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let activeProviderId = speechFeedbackService.effectiveProviderId,
                       let plugin = pluginManager.loadedTTSPlugin(for: activeProviderId),
                       plugin.instance.settingsView != nil {
                        Button(String(localized: "Configure Voice & Speed…")) {
                            SettingsNavigationCoordinator.shared.navigate(
                                to: .installedPlugin(pluginId: plugin.id)
                            )
                        }
                    }
                }
            }
        }

        Section(String(localized: "Output Formatting")) {
            Toggle(String(localized: "App-aware formatting"), isOn: Binding(
                get: { UserDefaults.standard.bool(forKey: UserDefaultsKeys.appFormattingEnabled) },
                set: { UserDefaults.standard.set($0, forKey: UserDefaultsKeys.appFormattingEnabled) }
            ))

            Text(String(localized: "When enabled, TypeWhisper uses target-app rules and available cursor context for smarter insertion. Workflow output format settings still choose the inserted format for each workflow."))
                .font(.caption)
                .foregroundStyle(.secondary)

            Toggle(String(localized: "Normalize spoken numbers to digits"), isOn: $numberNormalizationEnabled)

            Picker(String(localized: "Convert numbers to digits"), selection: $numberNormalizationMinimumValue) {
                Text(String(localized: "Always")).tag(0)
                Text(String(localized: "10 and above")).tag(10)
                Text(String(localized: "100 and above")).tag(100)
            }
            .disabled(!numberNormalizationEnabled)

            Text(String(localized: "Smaller numbers stay as spoken words. Decimals and digit sequences still convert to digits. Existing digits stay unchanged."))
                .font(.caption)
                .foregroundStyle(.secondary)

            Toggle(String(localized: "Strip final period from standalone values"), isOn: Binding(
                get: { UserDefaults.standard.bool(forKey: UserDefaultsKeys.stripFinalPeriodFromStandaloneValuesEnabled) },
                set: { UserDefaults.standard.set($0, forKey: UserDefaultsKeys.stripFinalPeriodFromStandaloneValuesEnabled) }
            ))

            Text(String(localized: "Removes a model-added period when a dictated email address, URL, number, or version string is inserted on its own, keeping the value usable in form fields. Abbreviations, dates, and sentences are left alone."))
                .font(.caption)
                .foregroundStyle(.secondary)

            Toggle(String(localized: "Remove comma between greeting and name"), isOn: $greetingCommaRemovalEnabled)

            Text(String(localized: "Writes “Hi, Anna” as “Hi Anna” when a dictated line starts with an English or German greeting and a name. Sentences such as “Hi, how are you” keep their comma."))
                .font(.caption)
                .foregroundStyle(.secondary)

            Toggle(String(localized: "Put greeting and sign-off on their own lines"), isOn: $greetingLineBreaksEnabled)

            Text(String(localized: "Lays out a dictated message like an email: “Hi Anna,” gets its own line with a blank line after it, and “Best regards, Paul” ends the message on two lines. Works in English, German, Spanish, French and Italian. Chats, terminals and code editors keep the text as dictated."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        SpokenPunctuationSettingsSection()

        Section(String(localized: "Clipboard")) {
            Toggle(String(localized: "Preserve clipboard content"), isOn: $dictation.preserveClipboard)

            Text(String(localized: "Restores your clipboard after text insertion. Without this, your clipboard contains the transcribed text after dictation."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        TerminalAppsSettingsSection()
    }
}

// MARK: - Terminal Apps

private struct TerminalAppsSettingsSection: View {
    @ObservedObject private var installedAppsViewModel = ServiceContainer.shared.installedAppsViewModel
    @State private var bundleIdentifiers = TerminalAppsSettingsSection.savedBundleIdentifiers()
    @State private var isPickingApps = false

    var body: some View {
        Section(String(localized: "Terminal Apps")) {
            ForEach(bundleIdentifiers, id: \.self) { bundleId in
                WorkflowSelectionRow(
                    title: appName(for: bundleId),
                    subtitle: bundleId,
                    icon: installedApp(for: bundleId)?.icon
                ) {
                    bundleIdentifiers.removeAll { $0 == bundleId }
                }
            }

            Button(String(localized: "Select Apps…")) {
                isPickingApps = true
            }
            .sheet(isPresented: $isPickingApps) {
                WorkflowAppPickerSheet(
                    installedApps: installedAppsViewModel.installedApps,
                    selectedBundleIdentifiers: $bundleIdentifiers
                )
            }

            Text(String(localized: "TypeWhisper pastes dictations into terminal apps and does not report “No text field detected” for them, because a terminal often shows pasted text only once the shell echoes it. Terminal, iTerm2, WezTerm, Warp, Ghostty, cmux and agterm are always included. Add another terminal if dictating into it ends with that message."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .task {
            await installedAppsViewModel.loadIfNeeded()
        }
        .onAppear {
            bundleIdentifiers = Self.savedBundleIdentifiers()
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            let saved = Self.savedBundleIdentifiers()
            if saved != bundleIdentifiers { bundleIdentifiers = saved }
        }
        .onChange(of: bundleIdentifiers) { _, newValue in
            UserDefaults.standard.set(newValue, forKey: UserDefaultsKeys.terminalAppBundleIdentifiers)
        }
    }

    private static func savedBundleIdentifiers() -> [String] {
        UserDefaults.standard.stringArray(forKey: UserDefaultsKeys.terminalAppBundleIdentifiers) ?? []
    }

    private func installedApp(for bundleId: String) -> InstalledApp? {
        installedAppsViewModel.installedApps.first { $0.id == bundleId }
    }

    private func appName(for bundleId: String) -> String {
        installedApp(for: bundleId)?.name ?? workflowAppDisplayName(for: bundleId)
    }
}

// MARK: - Silence Duration

private struct SilenceDurationField: View {
    @Binding var duration: TimeInterval
    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var locale: Locale {
        Locale(identifier: preferredAppLanguageCode())
    }

    var body: some View {
        LabeledContent(String(localized: "Silence duration")) {
            HStack(spacing: 6) {
                TextField(String(localized: "Silence duration"), text: $text)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: 56)
                    .focused($isFocused)
                    .onSubmit(commit)
                    .accessibilityHint(String(localized: "Seconds, from 1 to 10"))
                Text(String(localized: "seconds"))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            text = DictationSilenceDurationInput.text(for: duration, locale: locale)
        }
        .onChange(of: text) { _, newValue in
            let filtered = DictationSilenceDurationInput.filtered(newValue)
            if filtered != newValue {
                text = filtered
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused {
                commit()
            }
        }
        .onChange(of: duration) { _, newValue in
            guard !isFocused else { return }
            text = DictationSilenceDurationInput.text(for: newValue, locale: locale)
        }
        .onDisappear(perform: commit)
    }

    private func commit() {
        if let value = DictationSilenceDurationInput.duration(from: text), value != duration {
            duration = value
        }
        text = DictationSilenceDurationInput.text(for: duration, locale: locale)
    }
}

// MARK: - Sound Event Picker

private struct SoundEventPicker: View {
    let event: SoundEvent
    let soundService: SoundService
    @Binding var customSounds: [String]
    @State private var selection: String

    init(event: SoundEvent, soundService: SoundService, customSounds: Binding<[String]>) {
        self.event = event
        self.soundService = soundService
        self._customSounds = customSounds
        self._selection = State(initialValue: soundService.choice(for: event).storageKey)
    }

    var body: some View {
        HStack {
            Picker(event.displayName, selection: $selection) {
                Text(String(localized: "Default")).tag(event.defaultChoice.storageKey)

                Divider()

                ForEach(SoundChoice.bundledSounds, id: \.name) { sound in
                    Text(sound.displayName).tag(SoundChoice.bundled(sound.name).storageKey)
                }

                if !customSounds.isEmpty {
                    Divider()
                    ForEach(customSounds, id: \.self) { name in
                        Text(name).tag(SoundChoice.custom(name).storageKey)
                    }
                }

                Divider()

                ForEach(SoundChoice.systemSounds, id: \.self) { name in
                    Text(name).tag(SoundChoice.system(name).storageKey)
                }

                Divider()

                Text(String(localized: "None")).tag(SoundChoice.none.storageKey)
            }
            .onChange(of: selection) { _, newValue in
                let choice = SoundChoice(storageKey: newValue)
                soundService.updateChoice(for: event, choice: choice)
                soundService.preview(choice)
            }

            Button {
                soundService.preview(SoundChoice(storageKey: selection))
            } label: {
                Image(systemName: "speaker.wave.2")
            }
            .buttonStyle(.borderless)
            .help(String(localized: "Preview sound"))
            .accessibilityLabel(localizedAppText(
                "Preview sound for \(event.displayName)",
                de: "Sound für „\(event.displayName)“ abspielen",
                ja: "「\(event.displayName)」の音を再生",
                zh: "预览“\(event.displayName)”的声音",
                es: "Escuchar el sonido de \(event.displayName)",
                ru: "Прослушать звук для «\(event.displayName)»"
            ))

            Button {
                importCustomSound()
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(.borderless)
            .help(String(localized: "Add custom sound"))
            .accessibilityLabel(localizedAppText(
                "Add custom sound for \(event.displayName)",
                de: "Eigenen Sound für „\(event.displayName)“ hinzufügen",
                ja: "「\(event.displayName)」にカスタム音を追加",
                zh: "为“\(event.displayName)”添加自定义声音",
                es: "Agregar un sonido personalizado para \(event.displayName)",
                ru: "Добавить свой звук для «\(event.displayName)»"
            ))
        }
    }

    private func importCustomSound() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SoundChoice.allowedContentTypes
        panel.allowsMultipleSelection = false
        panel.message = String(localized: "Choose a sound file")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let filename = try soundService.importCustomSound(from: url)
            customSounds = SoundChoice.installedCustomSounds()
            selection = SoundChoice.custom(filename).storageKey
        } catch {
            // File copy failed - silently ignore
        }
    }
}

private struct MicrophonePriorityAccessibilityActions: ViewModifier {
    let canMoveUp: Bool
    let canMoveDown: Bool
    let moveUp: () -> Void
    let moveDown: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if canMoveUp && canMoveDown {
            content
                .accessibilityAction(named: Text(String(localized: "Move Up")), moveUp)
                .accessibilityAction(named: Text(String(localized: "Move Down")), moveDown)
        } else if canMoveUp {
            content
                .accessibilityAction(named: Text(String(localized: "Move Up")), moveUp)
        } else if canMoveDown {
            content
                .accessibilityAction(named: Text(String(localized: "Move Down")), moveDown)
        } else {
            content
        }
    }
}

private struct MicrophonePriorityDropDelegate: DropDelegate {
    let item: AudioInputDevicePriorityItem
    let audioDevice: AudioDeviceService
    @Binding var draggedItem: AudioInputDevicePriorityItem?

    func dropEntered(info: DropInfo) {
        guard let draggedItem,
              draggedItem != item,
              let fromIndex = audioDevice.inputDevicePriorityList.firstIndex(of: draggedItem),
              let toIndex = audioDevice.inputDevicePriorityList.firstIndex(of: item) else { return }

        let destination = toIndex > fromIndex ? toIndex + 1 : toIndex
        audioDevice.moveInputDevicePriorityItems(from: IndexSet(integer: index(fromIndex)), to: destination)
    }

    private func index(_ value: Int) -> Int { value }

    func performDrop(info: DropInfo) -> Bool {
        draggedItem = nil
        return true
    }
}

// MARK: - Permissions Banner

struct PermissionsBanner: View {
    @ObservedObject var dictation: DictationViewModel

    var body: some View {
        Section {
            if dictation.needsMicPermission {
                HStack {
                    Label(
                        String(localized: "Microphone access required"),
                        systemImage: "mic.slash"
                    )
                    .foregroundStyle(.red)

                    Spacer()

                    Button(String(localized: "Grant Access")) {
                        dictation.requestMicPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.small)
                }
                .onAppear { dictation.requestMicPermissionIfUndetermined() }
            }

#if APPSTORE
            if dictation.needsAccessibilityPermission {
                AppStorePermissionRow(dictation: dictation, kind: .accessibility, titleStyle: .short, labelColor: .red)
            }

            if dictation.needsInputMonitoringPermission {
                AppStorePermissionRow(dictation: dictation, kind: .inputMonitoring, titleStyle: .short, labelColor: .red)
            }
#else
            if dictation.needsAccessibilityPermission {
                HStack {
                    Label(
                        AccessibilityPermissionPane.neededToPasteText(),
                        systemImage: "lock.shield"
                    )
                    .foregroundStyle(.red)

                    Spacer()

                    Button(String(localized: "Grant Access")) {
                        dictation.requestAccessibilityPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.small)
                }
            }
#endif
        }
    }
}
