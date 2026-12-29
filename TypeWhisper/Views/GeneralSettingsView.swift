import SwiftUI
import ServiceManagement
import TypeWhisperPluginSDK

private func completeApplicationRelaunch(_ application: NSRunningApplication?, _ error: Error?) {
    guard application != nil, error == nil else {
        RelaunchSettingsPage.clear()
        return
    }
    Task { @MainActor in
        NSApplication.shared.terminate(nil)
    }
}

struct GeneralSettingsView: View {
    @ObservedObject private var launchAtLogin = ServiceContainer.shared.launchAtLoginController
    @ObservedObject private var updateCoordinator = ServiceContainer.shared.managedUpdateCoordinator
    @AppStorage(UserDefaultsKeys.updateChannel) private var selectedUpdateChannelRawValue = AppConstants.defaultReleaseChannel.rawValue
    @State private var appLanguage = preferredAppLanguageCode()
    @State private var showRestartAlert = false

    private var selectedUpdateChannel: AppConstants.ReleaseChannel {
        _ = selectedUpdateChannelRawValue
        return updateCoordinator.effectiveChannel.value
    }

    private var updateChannelBinding: Binding<AppConstants.ReleaseChannel> {
        Binding(
            get: { selectedUpdateChannel },
            set: { newChannel in
                guard selectedUpdateChannel != newChannel, !updateCoordinator.policy.isChannelLocked else { return }
                selectedUpdateChannelRawValue = newChannel.rawValue
                UpdateChecker.shared?.resetUpdateCycleAfterSettingsChange()
            }
        )
    }

    var body: some View {
        Form {
            Section(String(localized: "Language")) {
                Picker(String(localized: "App Language"), selection: $appLanguage) {
                    Text(String(localized: "English")).tag("en")
                    Text(String(localized: "Deutsch")).tag("de")
                    Text(String(localized: "日本語")).tag("ja")
                    Text(String(localized: "简体中文")).tag("zh-Hans")
                    Text(String(localized: "Español")).tag("es")
                    Text(verbatim: "Русский").tag("ru")
                }
                .onChange(of: appLanguage) {
                    UserDefaults.standard.set(appLanguage, forKey: UserDefaultsKeys.preferredAppLanguage)
                    UserDefaults.standard.set([appLanguage], forKey: "AppleLanguages")
                    showRestartAlert = true
                }
            }

            Section(String(localized: "Startup")) {
                Toggle(String(localized: "Launch at Login"), isOn: Binding(
                    get: { launchAtLogin.isEnabled || launchAtLogin.requiresApproval },
                    set: { launchAtLogin.setUserChoice($0) }
                ))
                .disabled(launchAtLogin.isLocked)
                .managedLockAccessibilityHint(isLocked: launchAtLogin.isLocked, reason: nil)

                Text(String(localized: "TypeWhisper will start automatically when you log in."))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if launchAtLogin.isLocked {
                    ManagedByOrganizationLabel()
                }

                if launchAtLogin.requiresApproval {
                    HStack {
                        Text(String(localized: "macOS needs your approval in Login Items before TypeWhisper can start at login."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(String(localized: "Open Login Items")) {
                            SMAppService.openSystemSettingsLoginItems()
                        }
                    }
                }
            }

            #if !APPSTORE
            Section(localizedAppText("Software Updates", de: "Software-Updates", zh: "软件更新")) {
                let updatePolicy = updateCoordinator.policy
                let checkRefusal = updateCoordinator.checkRefusal
                Picker(String(localized: "Update Channel"), selection: updateChannelBinding) {
                    ForEach(updatePolicy.selectableChannels(current: selectedUpdateChannel), id: \.self) { channel in
                        Text(channel.selectionDisplayName)
                            .tag(channel)
                    }
                }
                .pickerStyle(.menu)
                .disabled(updatePolicy.isChannelLocked)
                .managedLockAccessibilityHint(isLocked: updatePolicy.isChannelLocked, reason: nil)

                Text(selectedUpdateChannel.updateDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if updatePolicy.isChannelLocked {
                    ManagedByOrganizationLabel()
                } else if updatePolicy.allowedChannels != nil {
                    ManagedByOrganizationLabel(text: String(localized: "Your organization limits the available update channels."))
                }

                if let checkRefusal {
                    ManagedByOrganizationLabel(text: checkRefusal)
                } else if let version = updateCoordinator.announcedVersion {
                    ManagedByOrganizationLabel(text: String(localized: "TypeWhisper \(version) is available."))
                }

                LabeledContent(localizedAppText("Updates", de: "Updates", zh: "检查更新")) {
                    Button(String(localized: "Check for Updates...")) {
                        UpdateChecker.shared?.checkForUpdates()
                    }
                    .disabled(checkRefusal != nil || UpdateChecker.shared?.canCheckForUpdates() != true)
                    .managedLockAccessibilityHint(isLocked: checkRefusal != nil, reason: checkRefusal)
                }
            }
            #endif

            APIKeySyncSettingsSection()
        }
        .formStyle(.grouped)
        .frame(minWidth: 500, minHeight: 300)
        .onAppear { launchAtLogin.refreshStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            launchAtLogin.refreshStatus()
        }
        .alert(String(localized: "Restart Required"), isPresented: $showRestartAlert) {
            Button(String(localized: "Restart Now")) {
                ApplicationRelauncher.relaunch(reopening: .general)
            }
            Button(String(localized: "Later"), role: .cancel) {}
        } message: {
            Text(String(localized: "The language change will take effect after restarting TypeWhisper."))
        }
    }
}

/// The Settings page a relaunch opens again, so a restart started from Settings
/// does not leave the user without the window they were working in.
/// Stored in the defaults because the sandbox drops launch arguments.
enum RelaunchSettingsPage: String, CaseIterable {
    /// Home shows whether a permission granted before the restart is in effect.
    case home
    case dictation
    case models
    case hotkeys
    case appearance
    case history
    case dictionary
    case workflows
    case recorder
    case fileTranscription
    case general
    case integrations
    case advanced
    case about

    /// A launch long after the restart, for example after a crash, opens no window.
    static let maximumAge: TimeInterval = 60

    var tab: SettingsTab {
        switch self {
        case .home: .home
        case .dictation: .dictation
        case .models: .models
        case .hotkeys: .hotkeys
        case .appearance: .appearance
        case .history: .history
        case .dictionary: .dictionary
        case .workflows: .workflows
        case .recorder: .recorder
        case .fileTranscription: .fileTranscription
        case .general: .general
        case .integrations: .integrations
        case .advanced: .advanced
        case .about: .about
        }
    }

    func store(in defaults: UserDefaults = .standard, now: Date = Date()) {
        defaults.set(["page": rawValue, "date": now], forKey: UserDefaultsKeys.relaunchSettingsPage)
    }

    static func clear(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: UserDefaultsKeys.relaunchSettingsPage)
    }

    /// Returns the page the restart asked for and forgets it, so only the next launch opens it.
    static func consume(from defaults: UserDefaults = .standard, now: Date = Date()) -> RelaunchSettingsPage? {
        guard let entry = defaults.dictionary(forKey: UserDefaultsKeys.relaunchSettingsPage) else { return nil }
        clear(in: defaults)
        guard let rawValue = entry["page"] as? String,
              let date = entry["date"] as? Date,
              abs(now.timeIntervalSince(date)) <= maximumAge else { return nil }
        return RelaunchSettingsPage(rawValue: rawValue)
    }
}

@MainActor
enum ApplicationRelauncher {
    #if APPSTORE
    private static var pendingTermination: DispatchWorkItem?
    #endif

    static func relaunch(reopening settingsPage: RelaunchSettingsPage? = nil) {
        let bundleURL = Bundle.main.bundleURL
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        if let settingsPage {
            settingsPage.store()
        } else {
            RelaunchSettingsPage.clear()
        }
        #if APPSTORE
        AppStoreSingleInstance.markRelaunch()
        let terminate = DispatchWorkItem { NSApplication.shared.terminate(nil) }
        pendingTermination = terminate
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: config) { _, error in
            guard error != nil else { return }
            Task { @MainActor in
                ApplicationRelauncher.pendingTermination?.cancel()
                ApplicationRelauncher.pendingTermination = nil
                AppStoreSingleInstance.clearRelaunchMark()
                RelaunchSettingsPage.clear()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: terminate)
        #else
        NSWorkspace.shared.openApplication(
            at: bundleURL,
            configuration: config,
            completionHandler: completeApplicationRelaunch
        )
        #endif
    }
}
