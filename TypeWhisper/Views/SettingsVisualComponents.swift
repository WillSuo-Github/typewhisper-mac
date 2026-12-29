import SwiftUI

enum SettingsLayoutMetrics {
    static let pagePadding: CGFloat = 24
    static let sectionSpacing: CGFloat = 20
    static let cardSpacing: CGFloat = 14
    static let cardPadding: CGFloat = 16
    static let cardCornerRadius: CGFloat = 14
    static let compactCornerRadius: CGFloat = 9
    static let maxFormWidth: CGFloat = 780
    static let maxWideWidth: CGFloat = 980
}

// MARK: - Unified Toolbar Environment

private struct UsesUnifiedSettingsToolbarKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var usesUnifiedSettingsToolbar: Bool {
        get { self[UsesUnifiedSettingsToolbarKey.self] }
        set { self[UsesUnifiedSettingsToolbarKey.self] = newValue }
    }
}

// MARK: - Studio Visual Palette & Components

enum StudioIconTone: Hashable {
    case indigo
    case coral
    case electricBlue
    case amber
    case cyan
    case cobalt
    case emerald
    case violet
    case rose
    case slate
    case graphite
    case titanium
    case charcoal

    var topColor: Color {
        switch self {
        case .indigo: Color(red: 0.39, green: 0.45, blue: 0.96)
        case .coral: Color(red: 0.96, green: 0.37, blue: 0.36)
        case .electricBlue: Color(red: 0.34, green: 0.56, blue: 0.98)
        case .amber: Color(red: 0.97, green: 0.64, blue: 0.14)
        case .cyan: Color(red: 0.13, green: 0.69, blue: 0.93)
        case .cobalt: Color(red: 0.25, green: 0.53, blue: 0.97)
        case .emerald: Color(red: 0.13, green: 0.74, blue: 0.52)
        case .violet: Color(red: 0.58, green: 0.40, blue: 0.96)
        case .rose: Color(red: 0.95, green: 0.29, blue: 0.46)
        case .slate: Color(red: 0.43, green: 0.50, blue: 0.60)
        case .graphite: Color(red: 0.51, green: 0.54, blue: 0.59)
        case .titanium: Color(red: 0.38, green: 0.42, blue: 0.49)
        case .charcoal: Color(red: 0.46, green: 0.49, blue: 0.54)
        }
    }

    var bottomColor: Color {
        switch self {
        case .indigo: Color(red: 0.28, green: 0.33, blue: 0.84)
        case .coral: Color(red: 0.82, green: 0.22, blue: 0.22)
        case .electricBlue: Color(red: 0.20, green: 0.42, blue: 0.88)
        case .amber: Color(red: 0.84, green: 0.48, blue: 0.05)
        case .cyan: Color(red: 0.04, green: 0.52, blue: 0.79)
        case .cobalt: Color(red: 0.15, green: 0.39, blue: 0.87)
        case .emerald: Color(red: 0.05, green: 0.59, blue: 0.40)
        case .violet: Color(red: 0.44, green: 0.26, blue: 0.85)
        case .rose: Color(red: 0.82, green: 0.14, blue: 0.33)
        case .slate: Color(red: 0.31, green: 0.37, blue: 0.47)
        case .graphite: Color(red: 0.37, green: 0.40, blue: 0.45)
        case .titanium: Color(red: 0.26, green: 0.29, blue: 0.36)
        case .charcoal: Color(red: 0.33, green: 0.36, blue: 0.41)
        }
    }
}

/// Native macOS System Settings-caliber continuous squircle icon badge.
struct StudioSidebarIcon: View {
    let systemName: String
    let tone: StudioIconTone
    var size: CGFloat = 20

    private var cornerRadius: CGFloat {
        (size * 0.27).rounded()
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [tone.topColor, tone.bottomColor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.32), Color.white.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.6
                        )
                )
                .shadow(color: tone.bottomColor.opacity(0.24), radius: 1.5, y: 0.75)

            Image(systemName: systemName)
                .font(.system(size: size * 0.54, weight: .semibold))
                .foregroundStyle(.white)
                .symbolRenderingMode(.monochrome)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

enum StudioStatusStyle {
    case ready
    case warning
    case error
    case active
    case loading
    case neutral

    var tint: Color {
        switch self {
        case .ready: .green
        case .warning: .orange
        case .error: .red
        case .active: .accentColor
        case .loading: .accentColor
        case .neutral: .secondary
        }
    }
}

/// Crisp, compact macOS status badge with live dot, icon, or spinner.
struct StudioStatusPill: View {
    let text: String
    let style: StudioStatusStyle
    var systemImage: String? = nil
    var showsIndicator: Bool = true

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 5) {
            if showsIndicator {
                if style == .loading {
                    ProgressView()
                        .controlSize(.mini)
                        .scaleEffect(0.75)
                        .frame(width: 8, height: 8)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(style.tint)
                } else {
                    Circle()
                        .fill(style.tint)
                        .frame(width: 6, height: 6)
                }
            }

            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(style == .neutral ? AnyShapeStyle(.secondary) : AnyShapeStyle(style.tint))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background {
            Capsule()
                .fill(style.tint.opacity(colorScheme == .dark ? 0.16 : 0.11))
        }
        .overlay {
            Capsule()
                .strokeBorder(style.tint.opacity(colorScheme == .dark ? 0.28 : 0.20), lineWidth: 0.5)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

struct StudioSegmentOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String

    var id: Value { value }
}

/// Pure SwiftUI toolbar segmented control that avoids macOS 27's NSSegmentedControl
/// Liquid Glass toolbar double-text/clipping glitch while keeping crisp native ergonomics.
struct StudioToolbarSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [StudioSegmentOption<Value>]

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.title)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4.5)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(
                                        colorScheme == .dark
                                            ? Color.white.opacity(0.16)
                                            : Color.white.opacity(0.92)
                                    )
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(
                                                colorScheme == .dark
                                                    ? Color.white.opacity(0.14)
                                                    : Color.black.opacity(0.08),
                                                lineWidth: 0.5
                                            )
                                    )
                                    .shadow(
                                        color: Color.black.opacity(colorScheme == .dark ? 0.22 : 0.08),
                                        radius: 1.5,
                                        y: 0.5
                                    )
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2.5)
        .background {
            Capsule()
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.055))
        }
        .fixedSize()
    }
}

/// Authentic tactile macOS hardware keycap badge for keyboard shortcuts.
struct StudioKeycap: View {
    let label: String
    var compact: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(label)
            .font(.system(size: compact ? 11 : 12, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .padding(.horizontal, compact ? 7 : 9)
            .padding(.vertical, compact ? 2.5 : 3.5)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        colorScheme == .dark
                            ? Color.white.opacity(0.095)
                            : Color(nsColor: .controlBackgroundColor)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.20), Color.white.opacity(0.07)]
                                : [Color.black.opacity(0.10), Color.black.opacity(0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.75
                    )
            }
            .shadow(
                color: colorScheme == .dark ? Color.black.opacity(0.35) : Color.black.opacity(0.07),
                radius: 0.5,
                y: 1
            )
            .fixedSize()
    }
}

/// Refined section header for card-based studio layouts.
struct StudioSectionHeader<Accessory: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let accessory: Accessory

    init(
        _ title: String,
        subtitle: String? = nil,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.subtitle = subtitle
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            accessory
        }
    }
}

extension StudioSectionHeader where Accessory == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

struct SettingsPageHeader<Actions: View>: View {
    let title: String
    let summary: String?
    @ViewBuilder let actions: Actions
    @Environment(\.usesUnifiedSettingsToolbar) private var usesUnifiedSettingsToolbar

    init(
        _ title: String,
        summary: String? = nil,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.summary = summary
        self.actions = actions()
    }

    var body: some View {
        if usesUnifiedSettingsToolbar && summary == nil && Actions.self == EmptyView.self {
            EmptyView()
        } else {
            HStack(alignment: .center, spacing: 16) {
                if !usesUnifiedSettingsToolbar || summary != nil {
                    VStack(alignment: .leading, spacing: 3) {
                        if !usesUnifiedSettingsToolbar {
                            Text(title)
                                .font(.title2.weight(.semibold))
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityHeading(.h1)
                        }

                        if let summary {
                            Text(summary)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }

                Spacer(minLength: 16)

                actions
                    .controlSize(.small)
            }
            .frame(minHeight: usesUnifiedSettingsToolbar ? 24 : 28)
            .padding(.horizontal, SettingsLayoutMetrics.pagePadding)
            .padding(.vertical, usesUnifiedSettingsToolbar ? 10 : 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if usesUnifiedSettingsToolbar {
                    Color.clear
                } else if #available(macOS 27, *) {
                    Color.clear
                } else {
                    Rectangle()
                        .fill(.bar)
                }
            }
        }
    }
}

extension SettingsPageHeader where Actions == EmptyView {
    init(_ title: String, summary: String? = nil) {
        self.init(title, summary: summary) {
            EmptyView()
        }
    }
}

struct SettingsCard<Content: View>: View {
    let selected: Bool
    let accent: Color
    var hovered: Bool = false
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var colorScheme

    init(
        selected: Bool = false,
        accent: Color = .accentColor,
        hovered: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.selected = selected
        self.accent = accent
        self.hovered = hovered
        self.content = content()
    }

    var body: some View {
        content
            .padding(SettingsLayoutMetrics.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: SettingsLayoutMetrics.cardCornerRadius, style: .continuous)
                    .fill(cardFill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: SettingsLayoutMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: selected ? 1.5 : 0.75)
            }
            .shadow(
                color: colorScheme == .dark
                    ? Color.black.opacity(selected ? 0.22 : 0.12)
                    : Color.black.opacity(hovered ? 0.065 : 0.035),
                radius: hovered ? 6 : 3,
                y: hovered ? 2 : 1
            )
    }

    private var cardFill: AnyShapeStyle {
        if selected {
            return AnyShapeStyle(
                accent.opacity(colorScheme == .dark ? 0.14 : 0.075)
            )
        }
        if colorScheme == .dark {
            return AnyShapeStyle(Color.white.opacity(hovered ? 0.068 : 0.046))
        }
        return AnyShapeStyle(
            hovered
                ? Color(nsColor: .controlBackgroundColor)
                : Color(nsColor: .controlBackgroundColor).opacity(0.92)
        )
    }

    private var cardBorder: AnyShapeStyle {
        if selected {
            return AnyShapeStyle(accent.opacity(0.82))
        }
        if hovered {
            return AnyShapeStyle(Color.primary.opacity(colorScheme == .dark ? 0.18 : 0.13))
        }
        return AnyShapeStyle(
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color.white.opacity(0.12), Color.white.opacity(0.05)]
                    : [Color.black.opacity(0.06), Color.black.opacity(0.09)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

struct SettingsEmptyState<Action: View>: View {
    let systemImage: String
    let title: String
    let message: String
    @ViewBuilder let action: Action

    init(
        systemImage: String,
        title: String,
        message: String,
        @ViewBuilder action: () -> Action
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.action = action()
    }

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(0.05))
                    .frame(width: 60, height: 60)
                Image(systemName: systemImage)
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 5) {
                Text(title)
                    .font(.headline)

                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
            }

            action
                .padding(.top, 2)
        }
        .padding(SettingsLayoutMetrics.pagePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension SettingsEmptyState where Action == EmptyView {
    init(systemImage: String, title: String, message: String) {
        self.init(systemImage: systemImage, title: title, message: message) {
            EmptyView()
        }
    }
}

/// Makes a card that opens on click reachable from the keyboard: with keyboard navigation on,
/// Tab focuses it like a button, the focus ring follows the card's shape, and Space or Return
/// performs the click action. Apply it before the card's accessibility modifiers so VoiceOver
/// keeps reading the card as one element with its named actions.
struct KeyboardActivatableCard: ViewModifier {
    let cornerRadius: CGFloat
    var isEnabled = true
    let action: () -> Void

    func body(content: Content) -> some View {
        if isEnabled {
            // The focus sits on a layer behind the card rather than on the card itself: a
            // focused control inside the card, such as its switch, then keeps Space and Return,
            // and Tab still reaches the card before its controls.
            content.background {
                Color.clear
                    // The focus ring follows this shape; it has to be set before `focusable`.
                    .contentShape(.focusEffect, RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    // `.activate` puts the card in the Tab order only when keyboard navigation
                    // is on, the same rule macOS applies to buttons.
                    .focusable(interactions: .activate)
                    .onKeyPress(keys: [.space, .return], phases: [.down, .repeat]) { press in
                        // A held key repeats; one press opens the card once.
                        if press.phase == .down {
                            action()
                        }
                        return .handled
                    }
                    // The card already offers this action to VoiceOver; the layer would only add
                    // an unnamed element.
                    .accessibilityHidden(true)
            }
        } else {
            content
        }
    }
}

extension View {
    func keyboardActivatableCard(
        cornerRadius: CGFloat = SettingsLayoutMetrics.cardCornerRadius,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        modifier(KeyboardActivatableCard(cornerRadius: cornerRadius, isEnabled: isEnabled, action: action))
    }

    /// Gives selectable text a VoiceOver label without crashing.
    ///
    /// `.textSelection(.enabled)` backs the text with an AppKit element. An accessibility modifier
    /// in the same chain makes SwiftUI read the label through that element, and the element asks
    /// SwiftUI for the label again. When an accessibility client such as VoiceOver reads the text,
    /// this repeats until the main thread's stack overflows (#2004). The label therefore sits on a
    /// plain container around the text, and the text itself keeps no accessibility modifiers.
    /// The container replaces the text for VoiceOver, so the text is read once, as static text.
    @ViewBuilder
    func selectableTextAccessibilityLabel(_ label: String, value: String? = nil) -> some View {
        let container = HStack(spacing: 0) {
            self
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(label)

        if let value {
            container.accessibilityValue(value)
        } else {
            container
        }
    }
}

/// A short, visible confirmation for an action that otherwise changes nothing on
/// screen, such as copying or exporting. VoiceOver hears the same text.
@MainActor
final class ActionConfirmation: ObservableObject {
    struct Message: Equatable {
        let text: String
        let isError: Bool
        /// The control that triggered it, for a confirmation next to one of several rows.
        let source: String
        fileprivate let id = UUID()
    }

    @Published private(set) var message: Message?

    private let duration: Duration
    private let announcementService: AccessibilityAnnouncementService?
    private var resetTask: Task<Void, Never>?

    /// Without a service, the app's shared announcement service is used.
    init(duration: Duration = .seconds(3), announcementService: AccessibilityAnnouncementService? = nil) {
        self.duration = duration
        self.announcementService = announcementService
    }

    func show(_ text: String, source: String = "", isError: Bool = false) {
        resetTask?.cancel()
        let message = Message(text: text, isError: isError, source: source)
        self.message = message

        let service = announcementService ?? ServiceContainer.shared.accessibilityAnnouncementService
        if isError {
            service.announceError(text)
        } else {
            service.announce(text)
        }

        let duration = duration
        resetTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: duration)
            } catch {
                return
            }
            guard let self, self.message?.id == message.id else { return }
            self.message = nil
        }
    }

    func message(for source: String) -> Message? {
        message?.source == source ? message : nil
    }
}

/// An `ActionConfirmation` message with a checkmark, or a warning sign for an error,
/// so the outcome is not shown by color alone.
struct ActionConfirmationLabel: View {
    let message: ActionConfirmation.Message

    var body: some View {
        Label(message.text, systemImage: message.isError ? "exclamationmark.triangle.fill" : "checkmark")
            .font(.caption)
            .foregroundStyle(message.isError ? AnyShapeStyle(Color.red) : AnyShapeStyle(.secondary))
            .fixedSize(horizontal: false, vertical: true)
            .transition(.opacity)
    }
}

/// The entry of an engine picker that uses the default engine, which is chosen on
/// the Dictation page (#1549).
enum DefaultEngineChoice {
    /// Names the engine the entry uses right now, or says that none is available.
    static func title(engineName: String?) -> String {
        guard let engineName = nonEmpty(engineName) else {
            return String(localized: "Default Engine (none available)")
        }
        return String(localized: "Default Engine (\(engineName))")
    }

    /// Shown on the Dictation page while the saved default engine is unavailable;
    /// names the engine dictation uses until it is back, if there is one.
    static func unavailableSavedEngineNotice(savedEngineName: String?, fallbackEngineName: String?) -> String {
        switch (nonEmpty(savedEngineName), nonEmpty(fallbackEngineName)) {
        case let (saved?, fallback?):
            String(localized: "Your default engine, \(saved), is not available right now. Dictation uses \(fallback) until it is available again.")
        case let (nil, fallback?):
            String(localized: "Your default engine is not available right now. Dictation uses \(fallback) until it is available again.")
        case let (saved?, nil):
            String(localized: "Your default engine, \(saved), is not available right now.")
        case (nil, nil):
            String(localized: "Your default engine is not available right now.")
        }
    }

    private static func nonEmpty(_ name: String?) -> String? {
        guard let name, !name.isEmpty else { return nil }
        return name
    }

    static var changeTitle: String {
        String(localized: "Change Default Engine")
    }

    static var changeAccessibilityHint: String {
        String(localized: "Opens the Models & Engines page in Settings.")
    }

    @MainActor
    static func openDictationSettings() {
        SettingsNavigationCoordinator.shared.navigate(to: .models)
    }
}

/// Opens the Models & Engines page from an engine picker while it uses the default engine.
struct DefaultEngineSettingsLink: View {
    var body: some View {
        Button(DefaultEngineChoice.changeTitle) {
            DefaultEngineChoice.openDictationSettings()
        }
        .buttonStyle(.link)
        .font(.caption)
        .accessibilityHint(DefaultEngineChoice.changeAccessibilityHint)
    }
}
