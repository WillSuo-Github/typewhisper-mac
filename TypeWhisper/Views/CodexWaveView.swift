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

/// Lightweight privacy-safe telemetry for floating capsule timing and audio levels.
/// Writes numeric diagnostics only (never transcripts or audio) to
/// `~/Library/Logs/TypeWhisper/capsule-diag.log`, capped at ~200 KB.
enum CapsuleDiagnostics {
    private static let queue = DispatchQueue(label: "com.typewhisper.capsule-diag", qos: .utility)
    private static let maxBytes: UInt64 = 200_000

    private static var logURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/TypeWhisper", isDirectory: true)
            .appendingPathComponent("capsule-diag.log")
    }

    static func log(_ message: String) {
        let ts = ISO8601DateFormatter.string(
            from: Date(),
            timeZone: .current,
            formatOptions: [.withInternetDateTime, .withFractionalSeconds]
        )
        let line = "[\(ts)] \(message)\n"
        queue.async {
            let url = logURL
            let dir = url.deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
               let size = attrs[.size] as? UInt64, size > maxBytes {
                try? FileManager.default.removeItem(at: url)
            }
            guard let data = line.data(using: .utf8) else { return }
            if let handle = try? FileHandle(forWritingTo: url) {
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                try? handle.close()
            } else {
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}

/// Unified high-sensitivity voice intensity sampler shared by all studio capsules.
/// Combines raw RMS headroom (for loud mics) with dB-normalized level (for quiet/Bluetooth mics)
/// so normal speech always drives clear, responsive motion while silence settles cleanly to 0.
@MainActor
func liveCapsuleVoiceIntensity(
    meter: IndicatorLevelMeter,
    source: IndicatorPresentationState.Source
) -> (intensity: Double, rawRMS: Float, meterLevel: Float) {
    let meterLevel = meter.level
    if source == .dictation {
        let rms = DictationViewModel.shared.microphoneRMS
        guard meter.hasRecentSample || rms > 0.0005 else {
            return (0, rms, meterLevel)
        }
        let rmsIntensity = CodexWaveMotion.intensity(rms: rms)
        let dbLevel = Double(meterLevel.isFinite ? meterLevel : 0)
        // Normal speaking on built-in/headset mics sits around meter 0.20–0.55 (-48 to -34 dB).
        let dbIntensity = dbLevel > 0.025 ? pow(min(1, (dbLevel - 0.025) / 0.68), 0.72) : 0
        return (max(rmsIntensity, dbIntensity), rms, meterLevel)
    }
    guard meter.hasRecentSample else { return (0, 0, meterLevel) }
    return (Double(min(1, max(0, meterLevel))), 0, meterLevel)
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
            liveCapsuleVoiceIntensity(meter: meter, source: source)
        }
        view.ensureRunningIfAttached()
    }

    static func dismantleNSView(_ view: CodexMeterView, coordinator: Coordinator) {
        view.stop(reason: "dismantle")
    }
}

/// Drive only the six layers on a main-runloop timer so floating non-activating panels
/// across multiple displays never stall on occlusionState or per-screen CADisplayLink.
private final class CodexMeterView: NSView {
    var sample: () -> (intensity: Double, rawRMS: Float, meterLevel: Float) = { (0, 0, 0) }
    var reduceMotion = false
    private var motion = CodexWaveMotion()
    private var timer: Timer?
    private var previousTime = 0.0
    private var tickCount = 0
    private var maxRMS: Float = 0
    private var maxMeterLevel: Float = 0
    private var maxIntensity: Double = 0
    private var maxBarLevel: Double = 0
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
        if newWindow == nil {
            stop(reason: "detach")
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        ensureRunningIfAttached()
    }

    override func viewDidHide() { super.viewDidHide(); stop(reason: "hide") }
    override func viewDidUnhide() { super.viewDidUnhide(); ensureRunningIfAttached() }

    func ensureRunningIfAttached() {
        guard window != nil, !isHiddenOrHasHiddenAncestor else {
            stop(reason: "notVisible")
            return
        }
        guard timer == nil else { return }
        previousTime = CACurrentMediaTime()
        tickCount = 0
        maxRMS = 0
        maxMeterLevel = 0
        maxIntensity = 0
        maxBarLevel = 0
        let occ = window?.occlusionState.contains(.visible) == true
        let vis = window?.isVisible == true
        CapsuleDiagnostics.log("codex.start winVis=\(vis) occ=\(occ) bounds=\(Int(bounds.width))x\(Int(bounds.height))")
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        tick()
    }

    func stop(reason: String = "stop") {
        guard timer != nil else { return }
        timer?.invalidate()
        timer = nil
        CapsuleDiagnostics.log(
            String(
                format: "codex.stop reason=%@ ticks=%d maxRMS=%.5f maxMeter=%.3f maxInt=%.3f maxBar=%.3f",
                reason, tickCount, maxRMS, maxMeterLevel, maxIntensity, maxBarLevel
            )
        )
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = now - previousTime
        previousTime = now
        let s = sample()
        tickCount += 1
        maxRMS = max(maxRMS, s.rawRMS)
        maxMeterLevel = max(maxMeterLevel, s.meterLevel)
        maxIntensity = max(maxIntensity, s.intensity)
        motion.advance(intensity: s.intensity, elapsed: dt, reduceMotion: reduceMotion)
        if let peakBar = motion.levels.max() {
            maxBarLevel = max(maxBarLevel, peakBar)
        }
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
