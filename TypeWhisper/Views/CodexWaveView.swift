import AppKit
import SwiftUI

enum CapsuleWaveformStyle: String, CaseIterable, Identifiable {
    case codex
    case siri27
    case prism
    case braun
    case silk
    case halo

    var id: String { rawValue }

    var capsuleWidth: CGFloat {
        switch self {
        case .codex: CodexWaveMotion.width
        case .siri27: SiriWaveView.capsuleWidth
        case .prism: PrismCapsuleView.width
        case .braun: BraunVUMotion.width
        case .silk: SilkWaveMotion.width
        case .halo: HaloDotsMotion.width
        }
    }

    var displayName: String {
        switch self {
        case .codex: "Codex"
        case .siri27: "Siri27"
        case .prism: "Prism"
        case .braun: "Braun VU"
        case .silk: "Silk"
        case .halo: "Halo"
        }
    }

    var subtitle: String {
        switch self {
        case .codex: localizedAppText("6-bar minimal", de: "6 Balken", zh: "极简音柱")
        case .siri27: localizedAppText("Metal spectrum", de: "Metal-Spektrum", zh: "流体光谱")
        case .prism: localizedAppText("Optical ribbon", de: "Optisches Band", zh: "棱镜光带")
        case .braun: localizedAppText("Studio meter", de: "Studio-Pegel", zh: "博朗仪表")
        case .silk: localizedAppText("Harmonic curve", de: "Seidenwelle", zh: "丝绸声波")
        case .halo: localizedAppText("Ripple dots", de: "Lichtpunkte", zh: "星环涟漪")
        }
    }
}

struct CodexWaveView: View {
    let presentation: IndicatorPresentationData
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var expanded = false

    var body: some View {
        ZStack {
            Capsule().fill(.black)
                .overlay(Capsule().strokeBorder(.white.opacity(0.063), lineWidth: 1))
            if presentation.state == .recording {
                CodexMeterSurface(meter: presentation.levelMeter, source: presentation.source, reduceMotion: reduceMotion)
                    .id(presentation.source)
            } else {
                ProgressView().controlSize(.mini).environment(\.colorScheme, .dark)
            }
        }
        .frame(width: expanded ? CodexWaveMotion.width : 40, height: expanded ? CodexWaveMotion.height : 8)
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.2), radius: 4, y: 4)
        .frame(width: CodexWaveMotion.width, height: CodexWaveMotion.height, alignment: .bottom)
        .onAppear {
            withAnimation(reduceMotion ? nil : .timingCurve(0.77, 0, 0.175, 1, duration: 0.15)) {
                expanded = true
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    static var thumbnail: some View {
        Canvas { context, size in
            for bar in CodexWaveMotion.frames(for: CodexWaveMotion.preview, in: CGRect(origin: .zero, size: size)) {
                context.fill(Path(roundedRect: bar, cornerRadius: bar.width / 2), with: .color(.white))
            }
        }
        .frame(width: 48, height: 20)
        .background(.black, in: Capsule())
        .accessibilityHidden(true)
    }
}

private struct CodexMeterSurface: NSViewRepresentable {
    let meter: IndicatorLevelMeter
    let source: IndicatorPresentationState.Source
    let reduceMotion: Bool

    func makeNSView(context: Context) -> CodexMeterView {
        CodexMeterView(frame: .zero)
    }

    func updateNSView(_ view: CodexMeterView, context: Context) {
        view.reduceMotion = reduceMotion
        view.sample = { [meter, source] in
            guard meter.hasRecentSample else { return 0 }
            if source == .dictation {
                return CodexWaveMotion.intensity(rms: DictationViewModel.shared.microphoneRMS)
            }
            return Double(meter.level)
        }
    }

    static func dismantleNSView(_ view: CodexMeterView, coordinator: Coordinator) {
        view.stop()
    }
}

/// Drive only the six layers. Audio samples never invalidate the surrounding SwiftUI panel.
private final class CodexMeterView: NSView {
    var sample: () -> Double = { 0 }
    var reduceMotion = false
    private var motion = CodexWaveMotion()
    private var link: CADisplayLink?
    private var previousTime = 0.0
    private let columns = (0..<CodexWaveMotion.count).map { _ in CALayer() }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        for column in columns {
            column.backgroundColor = NSColor.white.cgColor
            layer?.addSublayer(column)
        }
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        stop()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: window)
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            NotificationCenter.default.addObserver(self, selector: #selector(updatePlayback),
                name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        updatePlayback()
    }

    override func viewDidHide() { super.viewDidHide(); stop() }
    override func viewDidUnhide() { super.viewDidUnhide(); updatePlayback() }

    @objc private func updatePlayback() {
        guard window?.occlusionState.contains(.visible) == true, !isHiddenOrHasHiddenAncestor else {
            stop()
            return
        }
        guard link == nil else { return }
        previousTime = CACurrentMediaTime()
        let display = displayLink(target: self, selector: #selector(tick(_:)))
        display.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30)
        link = display
        display.add(to: .main, forMode: .common)
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ display: CADisplayLink) {
        let now = display.targetTimestamp
        motion.advance(intensity: sample(), elapsed: now - previousTime, reduceMotion: reduceMotion)
        previousTime = now
        updateColumns()
    }

    override func layout() {
        super.layout()
        updateColumns()
    }

    private func updateColumns() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (column, rect) in zip(columns, CodexWaveMotion.frames(for: motion.levels, in: bounds)) {
            column.cornerRadius = rect.width / 2
            column.frame = rect
        }
        CATransaction.commit()
    }
}
