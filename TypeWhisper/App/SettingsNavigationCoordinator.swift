import Combine
import Foundation

enum LicenseSettingsNavigationTarget: Equatable, Sendable {
    case top
    case supporter
    case activationKey
}

struct SettingsNavigationRequest: Identifiable, Equatable {
    let id = UUID()
    let tab: SettingsTab
    let licenseTarget: LicenseSettingsNavigationTarget?
}

/// Sub-tabs inside redesigned Settings workspaces.
enum OverviewSettingsPart: Hashable, CaseIterable, Sendable {
    case overview, statistics
}

enum DictationSettingsPart: Hashable, CaseIterable, Sendable {
    case voiceAndMic, soundAndMute, formatting
}

enum ModelsSettingsPart: Hashable, CaseIterable, Sendable {
    case installed, discover
}

enum RecorderSettingsPart: Hashable, CaseIterable, Sendable {
    case recorder, meetings
}

enum HistorySettingsPart: Hashable, CaseIterable, Sendable {
    case history, recovery, sync
}

enum DictionarySettingsPart: Hashable, CaseIterable, Sendable {
    case dictionary, learning
}

enum VocabularySettingsPart: Hashable, CaseIterable, Sendable {
    case dictionary, snippets, learning
}

enum FilesSettingsPart: Hashable, CaseIterable, Sendable {
    case files, speakers
}

enum AboutSettingsPart: Hashable, CaseIterable, Sendable {
    case about, license, premium
}

@MainActor
final class SettingsNavigationCoordinator: ObservableObject {
    nonisolated(unsafe) static var shared: SettingsNavigationCoordinator!

    @Published private(set) var request: SettingsNavigationRequest?
    @Published var overviewPart: OverviewSettingsPart = .overview
    @Published var dictationPart: DictationSettingsPart = .voiceAndMic
    @Published var modelsPart: ModelsSettingsPart = .installed
    @Published var focusedPluginId: String?
    @Published var recorderPart: RecorderSettingsPart = .recorder
    @Published var historyPart: HistorySettingsPart = .history
    @Published var dictionaryPart: DictionarySettingsPart = .dictionary
    @Published var vocabularyPart: VocabularySettingsPart = .dictionary
    @Published var filesPart: FilesSettingsPart = .files
    @Published var aboutPart: AboutSettingsPart = .about

    /// Opens the Settings page where a Premium feature lives.
    func navigate(to destination: PremiumSettingsDestination) {
        switch destination {
        case .access:
            aboutPart = .premium
            navigate(to: .premium)
        case .calendarMeeting:
            recorderPart = .meetings
            navigate(to: .recorder)
        case .correctionLearning:
            vocabularyPart = .learning
            dictionaryPart = .dictionary
            navigate(to: .dictionary)
        case .cloudSync:
            historyPart = .sync
            navigate(to: .history)
        case .speakerWorkspace:
            filesPart = .speakers
            navigate(to: .speakers)
        case .pairedDevices:
            // Paired devices have no other Settings page, so their Premium
            // window is where the settings live.
            PremiumSettingsWindowManager.shared.present(.pairedDevices)
        }
    }

    func navigate(to tab: SettingsTab, licenseTarget: LicenseSettingsNavigationTarget? = nil) {
        switch tab {
        case .home:
            overviewPart = .overview
        case .statistics:
            overviewPart = .statistics
        case .models:
            modelsPart = .installed
        case .integrations:
            modelsPart = .discover
        case .installedPlugin(let pluginId):
            modelsPart = .installed
            focusedPluginId = pluginId
        case .dictationRecovery:
            historyPart = .recovery
        case .snippets:
            vocabularyPart = .snippets
        case .dictionary:
            vocabularyPart = .dictionary
        case .fileTranscription:
            filesPart = .files
        case .speakers:
            filesPart = .speakers
        case .about:
            aboutPart = .about
        case .license:
            aboutPart = .license
        case .premium:
            aboutPart = .premium
        default:
            break
        }
        request = SettingsNavigationRequest(tab: tab, licenseTarget: licenseTarget)
    }

    func openModels(focusedPluginId: String? = nil) {
        modelsPart = .installed
        if let focusedPluginId {
            self.focusedPluginId = focusedPluginId
        }
        request = SettingsNavigationRequest(tab: .models, licenseTarget: nil)
    }

    func openDictation(_ part: DictationSettingsPart) {
        dictationPart = part
        request = SettingsNavigationRequest(tab: .dictation, licenseTarget: nil)
    }

    func navigateToLicense(target: LicenseSettingsNavigationTarget) {
        #if APPSTORE
        aboutPart = .premium
        navigate(to: .premium)
        #else
        aboutPart = .license
        navigate(to: .license, licenseTarget: target)
        #endif
    }
}
