import AppKit
import MetalKit
import SwiftUI

// MARK: - Shared Audio Sample Bridge

@MainActor
private func capsuleIntensitySample(
    meter: IndicatorLevelMeter,
    source: IndicatorPresentationState.Source
) -> Double {
    guard meter.hasRecentSample else { return 0 }
    if source == .dictation {
        return CodexWaveMotion.intensity(rms: DictationViewModel.shared.microphoneRMS)
    }
    return Double(min(1, max(0, meter.level)))
}

// MARK: - Shared Studio Capsule Shell

private struct StudioCapsuleShell<Content: View>: View {
    let width: CGFloat
    let height: CGFloat
    let theme: IndicatorTheme
    let isDarkSurface: Bool
    let borderGradient: LinearGradient?
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        ZStack {
            surfaceBackground
            content()
        }
        .frame(width: expanded ? width : 42, height: expanded ? height : 10)
        .clipShape(Capsule())
        .overlay(surfaceBorder)
        .shadow(
            color: .black.opacity(theme == .glass ? 0.14 : (isDarkSurface ? 0.28 : 0.14)),
            radius: theme == .glass ? 6 : 8,
            y: 4
        )
        .frame(width: width, height: height, alignment: .bottom)
        .onAppear {
            withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.18)) {
                expanded = true
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var surfaceBackground: some View {
        switch theme {
        case .classic:
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.08, green: 0.09, blue: 0.13), Color(red: 0.04, green: 0.05, blue: 0.07)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        case .light:
            Capsule()
                .fill(.regularMaterial)
                .overlay(Capsule().fill(Color.white.opacity(0.45)))
        case .glass:
            if #available(macOS 26.0, *) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: isDarkSurface
                                ? [Color(red: 0.10, green: 0.12, blue: 0.18).opacity(0.68), Color(red: 0.04, green: 0.05, blue: 0.09).opacity(0.76)]
                                : [Color.white.opacity(0.28), Color.white.opacity(0.14)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .glassEffect(.clear, in: Capsule())
                    .overlay(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(isDarkSurface ? 0.10 : 0.30), Color.clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                            .padding(1)
                    )
            } else {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(isDarkSurface ? Color.black.opacity(0.54) : Color.white.opacity(0.22)))
            }
        }
    }

    @ViewBuilder
    private var surfaceBorder: some View {
        if let borderGradient {
            Capsule().strokeBorder(borderGradient, lineWidth: 0.85)
        } else {
            Capsule().strokeBorder(
                LinearGradient(
                    colors: isDarkSurface
                        ? [Color.white.opacity(0.22), Color.white.opacity(0.06)]
                        : [Color.black.opacity(0.10), Color.black.opacity(0.16)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.75
            )
        }
    }
}

// MARK: - 1. Prism Optical Ribbon Capsule (Metal)

struct PrismCapsuleView: View {
    static let width: CGFloat = 98
    static let height: CGFloat = 32

    let presentation: IndicatorPresentationData
    let theme: IndicatorTheme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var usesLightPalette: Bool {
        theme == .light
    }

    var body: some View {
        StudioCapsuleShell(
            width: Self.width,
            height: Self.height,
            theme: theme,
            isDarkSurface: !usesLightPalette,
            borderGradient: LinearGradient(
                colors: usesLightPalette
                    ? [
                        Color(red: 0.16, green: 0.62, blue: 0.98).opacity(0.34),
                        Color(red: 0.56, green: 0.36, blue: 0.95).opacity(0.28),
                        Color(red: 0.92, green: 0.34, blue: 0.68).opacity(0.30)
                    ]
                    : [
                        Color(red: 0.36, green: 0.90, blue: 1.00).opacity(0.38),
                        Color(red: 0.66, green: 0.54, blue: 1.00).opacity(0.30),
                        Color(red: 1.00, green: 0.60, blue: 0.88).opacity(0.32)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            PrismMetalSurface(
                mode: presentation.state == .recording
                    ? .live(meter: presentation.levelMeter, source: presentation.source)
                    : .processing,
                lightMode: usesLightPalette,
                reduceMotion: reduceMotion
            )
            .id(presentation.source)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
        }
    }

    static func thumbnail(theme: IndicatorTheme, colorScheme: ColorScheme) -> some View {
        let light = theme == .light
        let glass = theme == .glass
        return ZStack {
            if light {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.96), Color(white: 0.89)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            } else if glass {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.12, green: 0.14, blue: 0.22), Color(red: 0.05, green: 0.06, blue: 0.11)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.16), Color.clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                            .padding(1)
                    )
            } else {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.07, green: 0.08, blue: 0.12), Color(red: 0.03, green: 0.04, blue: 0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }

            PrismMetalSurface(mode: .previewStill, lightMode: light, reduceMotion: true)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
        }
        .frame(width: 78, height: 28)
        .clipShape(Capsule())
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [
                        Color(red: 0.36, green: 0.90, blue: 1.00).opacity(light ? 0.45 : (glass ? 0.50 : 0.38)),
                        Color(red: 0.66, green: 0.54, blue: 1.00).opacity(glass ? 0.42 : 0.32),
                        Color(red: 1.00, green: 0.60, blue: 0.88).opacity(light ? 0.42 : (glass ? 0.44 : 0.34))
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.85
            )
        )
        .accessibilityHidden(true)
    }
}

private struct PrismUniformsPayload {
    var resolution: SIMD2<Float>
    var time: Float
    var level: Float
    var lightMode: Float
    var processing: Float
}

@MainActor
private final class PrismRenderer {
    static let shared = PrismRenderer()
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "siriFullscreenVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "prismWaveFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }
        self.queue = queue
        self.pipeline = pipeline
    }
}

private struct PrismMetalSurface: View {
    enum Mode {
        case live(meter: IndicatorLevelMeter, source: IndicatorPresentationState.Source)
        case processing
        case previewStill

        var isStill: Bool {
            if case .previewStill = self { return true }
            return false
        }
    }

    let mode: Mode
    let lightMode: Bool
    let reduceMotion: Bool

    var body: some View {
        if let renderer = PrismRenderer.shared {
            PrismMTKViewRepresentable(
                renderer: renderer,
                mode: mode,
                lightMode: lightMode,
                reduceMotion: reduceMotion
            )
        } else {
            Capsule()
                .fill(LinearGradient(colors: [.cyan, .purple, .pink], startPoint: .leading, endPoint: .trailing))
                .frame(height: 3)
                .padding(.horizontal, 12)
        }
    }
}

private final class PrismMTKView: MTKView {
    override func layout() {
        super.layout()
        if bounds.width > 1, bounds.height > 1 {
            draw()
        }
    }
}

private struct PrismMTKViewRepresentable: NSViewRepresentable {
    let renderer: PrismRenderer
    let mode: PrismMetalSurface.Mode
    let lightMode: Bool
    let reduceMotion: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> MTKView {
        let view = PrismMTKView(frame: .zero, device: renderer.queue.device)
        view.layer?.isOpaque = false
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        view.preferredFramesPerSecond = 60
        view.isPaused = mode.isStill
        view.enableSetNeedsDisplay = mode.isStill
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.parent = self
        if view.isPaused != mode.isStill {
            view.enableSetNeedsDisplay = mode.isStill
            view.isPaused = mode.isStill
            view.needsDisplay = true
        } else if mode.isStill {
            view.needsDisplay = true
        }
    }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        var parent: PrismMTKViewRepresentable
        private var previousTime = CACurrentMediaTime()
        private var phase: Float = 0.85
        private var smoothedLevel: Float = 0
        private var hasRenderedFrame = false

        init(_ parent: PrismMTKViewRepresentable) { self.parent = parent }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            if !parent.mode.isStill && hasRenderedFrame {
                guard view.window?.occlusionState.contains(.visible) == true,
                      !view.isHiddenOrHasHiddenAncestor else { return }
            }
            guard let pass = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable,
                  let buffer = parent.renderer.queue.makeCommandBuffer(),
                  let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }

            hasRenderedFrame = true
            let now = CACurrentMediaTime()
            let dt = Float(min(0.1, max(0, now - previousTime)))
            previousTime = now

            let processingFlag: Float
            switch parent.mode {
            case .previewStill:
                smoothedLevel = 0.82
                phase = 1.15
                processingFlag = 0
            case .processing:
                let tau: Float = 0.14
                smoothedLevel += (0.28 - smoothedLevel) * (1 - exp(-dt / tau))
                if !parent.reduceMotion { phase += dt * 1.1 }
                processingFlag = 1
            case .live(let meter, let source):
                let target = Float(capsuleIntensitySample(meter: meter, source: source))
                let tau: Float = target > smoothedLevel ? 0.036 : 0.14
                smoothedLevel += (target - smoothedLevel) * (1 - exp(-dt / tau))
                if !parent.reduceMotion { phase += dt * (0.75 + smoothedLevel * 1.35) }
                processingFlag = 0
            }

            var uniforms = PrismUniformsPayload(
                resolution: SIMD2<Float>(Float(drawable.texture.width), Float(drawable.texture.height)),
                time: phase,
                level: smoothedLevel,
                lightMode: parent.lightMode ? 1 : 0,
                processing: processingFlag
            )
            encoder.setRenderPipelineState(parent.renderer.pipeline)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<PrismUniformsPayload>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }
    }
}

// MARK: - 2. Braun Precision VU Meter Capsule

struct BraunVUCapsuleView: View {
    let presentation: IndicatorPresentationData
    let theme: IndicatorTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    private var isIvoryBody: Bool {
        theme == .light
    }

    var body: some View {
        ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: isIvoryBody
                            ? [Color(red: 0.96, green: 0.955, blue: 0.935), Color(red: 0.90, green: 0.89, blue: 0.865)]
                            : [Color(red: 0.14, green: 0.145, blue: 0.165), Color(red: 0.08, green: 0.085, blue: 0.10)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            BraunVUMeterSurface(
                meter: presentation.levelMeter,
                source: presentation.source,
                processing: presentation.state != .recording,
                isIvoryBody: isIvoryBody,
                reduceMotion: reduceMotion
            )
            .id(presentation.source)
        }
        .frame(width: expanded ? BraunVUMotion.width : 46, height: expanded ? BraunVUMotion.height : 10)
        .clipShape(Capsule())
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: isIvoryBody
                        ? [Color.white.opacity(0.95), Color.black.opacity(0.14)]
                        : [Color.white.opacity(0.24), Color.white.opacity(0.05)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.85
            )
        )
        .shadow(color: .black.opacity(isIvoryBody ? 0.18 : 0.30), radius: 7, y: 4)
        .frame(width: BraunVUMotion.width, height: BraunVUMotion.height, alignment: .bottom)
        .onAppear {
            withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.17)) {
                expanded = true
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    static func thumbnail(theme: IndicatorTheme) -> some View {
        let ivory = theme == .light
        return Canvas { context, size in
            // Braun vermilion indicator LED on the left.
            let ledDiameter: CGFloat = 5.2
            let ledCenter = CGPoint(x: 11.5, y: size.height / 2)
            let glowRect = CGRect(x: ledCenter.x - 5.5, y: ledCenter.y - 5.5, width: 11, height: 11)
            context.fill(
                Path(ellipseIn: glowRect),
                with: .color(Color(red: 1.0, green: 0.27, blue: 0.13).opacity(0.28))
            )
            let ledRect = CGRect(
                x: ledCenter.x - ledDiameter / 2,
                y: ledCenter.y - ledDiameter / 2,
                width: ledDiameter,
                height: ledDiameter
            )
            context.fill(
                Path(ellipseIn: ledRect),
                with: .color(Color(red: 1.0, green: 0.27, blue: 0.13))
            )

            // Machined hairline divider.
            let dividerRect = CGRect(x: 19, y: (size.height - 10) / 2, width: 0.75, height: 10)
            context.fill(
                Path(dividerRect),
                with: .color(ivory ? Color.black.opacity(0.12) : Color.white.opacity(0.14))
            )

            // 11 precision LED segments with a peak-hold bar.
            let frames = BraunVUMotion.segmentFrames(in: CGRect(origin: .zero, size: size))
            for (idx, rect) in frames.enumerated() {
                let isLit = idx < BraunVUMotion.previewActiveSegments || idx == BraunVUMotion.previewPeakIndex
                let color: Color
                if !isLit {
                    color = ivory ? Color.black.opacity(0.10) : Color.white.opacity(0.12)
                } else if idx >= 9 {
                    color = Color(red: 1.0, green: 0.27, blue: 0.13)
                } else if idx >= 7 {
                    color = Color(red: 1.0, green: 0.69, blue: 0.13)
                } else {
                    color = ivory ? Color(red: 0.13, green: 0.14, blue: 0.17) : Color(white: 0.95)
                }
                context.fill(Path(roundedRect: rect, cornerRadius: rect.width / 2), with: .color(color))
            }
        }
        .frame(width: 82, height: 28)
        .background(
            LinearGradient(
                colors: ivory
                    ? [Color(red: 0.96, green: 0.955, blue: 0.935), Color(red: 0.90, green: 0.89, blue: 0.865)]
                    : [Color(red: 0.14, green: 0.145, blue: 0.165), Color(red: 0.08, green: 0.085, blue: 0.10)],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: Capsule()
        )
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: ivory
                        ? [Color.white.opacity(0.95), Color.black.opacity(0.15)]
                        : [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.85
            )
        )
        .accessibilityHidden(true)
    }
}

private struct BraunVUMeterSurface: NSViewRepresentable {
    let meter: IndicatorLevelMeter
    let source: IndicatorPresentationState.Source
    let processing: Bool
    let isIvoryBody: Bool
    let reduceMotion: Bool

    func makeNSView(context: Context) -> BraunVUMeterNSView {
        BraunVUMeterNSView(frame: .zero)
    }

    func updateNSView(_ view: BraunVUMeterNSView, context: Context) {
        view.processing = processing
        view.isIvoryBody = isIvoryBody
        view.reduceMotion = reduceMotion
        view.sample = { [meter, source] in
            capsuleIntensitySample(meter: meter, source: source)
        }
        view.applyPalette()
    }

    static func dismantleNSView(_ view: BraunVUMeterNSView, coordinator: Coordinator) {
        view.stop()
    }
}

private final class BraunVUMeterNSView: NSView {
    var sample: () -> Double = { 0 }
    var processing = false
    var isIvoryBody = false
    var reduceMotion = false

    private var motion = BraunVUMotion()
    private var link: CADisplayLink?
    private var previousTime = 0.0

    private let ledHaloLayer = CALayer()
    private let ledLayer = CALayer()
    private let dividerLayer = CALayer()
    private let trackLayers = (0..<BraunVUMotion.segmentCount).map { _ in CALayer() }
    private let fillLayers = (0..<BraunVUMotion.segmentCount).map { _ in CALayer() }

    private let vermilion = NSColor(srgbRed: 1.0, green: 0.27, blue: 0.13, alpha: 1.0).cgColor
    private let amber = NSColor(srgbRed: 1.0, green: 0.69, blue: 0.13, alpha: 1.0).cgColor

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        guard let root = layer else { return }

        ledHaloLayer.backgroundColor = vermilion
        ledHaloLayer.opacity = 0.28
        root.addSublayer(ledHaloLayer)

        ledLayer.backgroundColor = vermilion
        root.addSublayer(ledLayer)

        root.addSublayer(dividerLayer)

        for i in 0..<BraunVUMotion.segmentCount {
            root.addSublayer(trackLayers[i])
            fillLayers[i].opacity = 0
            root.addSublayer(fillLayers[i])
        }
        applyPalette()
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func applyPalette() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dividerLayer.backgroundColor = (isIvoryBody
            ? NSColor.black.withAlphaComponent(0.11)
            : NSColor.white.withAlphaComponent(0.14)).cgColor

        let trackColor = (isIvoryBody
            ? NSColor.black.withAlphaComponent(0.09)
            : NSColor.white.withAlphaComponent(0.12)).cgColor
        let baseLitColor = (isIvoryBody
            ? NSColor(srgbRed: 0.13, green: 0.14, blue: 0.17, alpha: 1.0)
            : NSColor(white: 0.96, alpha: 1.0)).cgColor
        let amberColor = (isIvoryBody
            ? NSColor(srgbRed: 0.85, green: 0.48, blue: 0.04, alpha: 1.0).cgColor
            : amber)

        for i in 0..<BraunVUMotion.segmentCount {
            trackLayers[i].backgroundColor = trackColor
            if i >= 9 {
                fillLayers[i].backgroundColor = vermilion
            } else if i >= 7 {
                fillLayers[i].backgroundColor = amberColor
            } else {
                fillLayers[i].backgroundColor = baseLitColor
            }
        }
        CATransaction.commit()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        stop()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: window)
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(updatePlayback),
                name: NSWindow.didChangeOcclusionStateNotification,
                object: window
            )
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
        display.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link = display
        display.add(to: .main, forMode: .common)
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ display: CADisplayLink) {
        let now = display.targetTimestamp
        motion.advance(
            intensity: sample(),
            elapsed: now - previousTime,
            processing: processing,
            reduceMotion: reduceMotion
        )
        previousTime = now
        renderFrame()
    }

    override func layout() {
        super.layout()
        renderFrame()
    }

    private func renderFrame() {
        guard bounds.width > 1, bounds.height > 1 else { return }
        let scale = min(bounds.height / BraunVUMotion.height, bounds.width / BraunVUMotion.width)

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        let ledDiameter = 5.6 * scale
        let haloDiameter = 11.5 * scale
        let ledX = bounds.minX + 14.5 * scale
        let midY = bounds.midY

        ledHaloLayer.frame = CGRect(x: ledX - haloDiameter / 2, y: midY - haloDiameter / 2, width: haloDiameter, height: haloDiameter)
        ledHaloLayer.cornerRadius = haloDiameter / 2
        ledHaloLayer.opacity = Float(motion.ledGlow * 0.32)

        ledLayer.frame = CGRect(x: ledX - ledDiameter / 2, y: midY - ledDiameter / 2, width: ledDiameter, height: ledDiameter)
        ledLayer.cornerRadius = ledDiameter / 2
        ledLayer.backgroundColor = processing ? amber : vermilion
        ledHaloLayer.backgroundColor = processing ? amber : vermilion

        let divH = 12.0 * scale
        dividerLayer.frame = CGRect(x: bounds.minX + 23.0 * scale, y: midY - divH / 2, width: 0.75 * scale, height: divH)

        let frames = BraunVUMotion.segmentFrames(in: bounds)
        for i in 0..<BraunVUMotion.segmentCount {
            let rect = frames[i]
            let r = rect.width / 2
            trackLayers[i].frame = rect
            trackLayers[i].cornerRadius = r
            fillLayers[i].frame = rect
            fillLayers[i].cornerRadius = r

            let isPeak = (motion.peakIndex == i)
            let alpha = isPeak ? max(0.95, motion.segmentIntensities[i]) : motion.segmentIntensities[i]
            fillLayers[i].opacity = Float(alpha)
        }

        CATransaction.commit()
    }
}

// MARK: - 3. Silk Harmonic Oscilloscope Capsule

struct SilkCapsuleView: View {
    let presentation: IndicatorPresentationData
    let theme: IndicatorTheme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var usesLightPalette: Bool {
        theme == .light
    }

    var body: some View {
        StudioCapsuleShell(
            width: SilkWaveMotion.width,
            height: SilkWaveMotion.height,
            theme: theme,
            isDarkSurface: !usesLightPalette,
            borderGradient: nil
        ) {
            SilkWaveSurface(
                meter: presentation.levelMeter,
                source: presentation.source,
                processing: presentation.state != .recording,
                lightMode: usesLightPalette,
                reduceMotion: reduceMotion
            )
            .id(presentation.source)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
    }

    static func thumbnail(theme: IndicatorTheme, colorScheme: ColorScheme) -> some View {
        let light = theme == .light
        let glass = theme == .glass
        return Canvas { context, size in
            let insetX: CGFloat = 9
            let drawWidth = size.width - insetX * 2
            let midY = size.height / 2
            let maxAmp = size.height * 0.36

            // Subtle axis baseline.
            var axis = Path()
            axis.move(to: CGPoint(x: insetX, y: midY))
            axis.addLine(to: CGPoint(x: size.width - insetX, y: midY))
            context.stroke(
                axis,
                with: .color(light ? Color.black.opacity(0.09) : Color.white.opacity(0.12)),
                lineWidth: 0.6
            )

            let secondaryPath = makeCurvePath(
                offsets: SilkWaveMotion.previewSecondaryOffsets(),
                insetX: insetX,
                width: drawWidth,
                midY: midY,
                maxAmp: maxAmp
            )
            context.stroke(
                secondaryPath,
                with: .color(
                    light
                        ? Color(red: 0.16, green: 0.48, blue: 0.92).opacity(0.35)
                        : Color(red: 0.54, green: 0.82, blue: 1.00).opacity(0.45)
                ),
                style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round)
            )

            let primaryPath = makeCurvePath(
                offsets: SilkWaveMotion.previewPrimaryOffsets(),
                insetX: insetX,
                width: drawWidth,
                midY: midY,
                maxAmp: maxAmp
            )
            context.stroke(
                primaryPath,
                with: .color(light ? Color(red: 0.10, green: 0.13, blue: 0.22) : .white),
                style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: 78, height: 28)
        .background(
            LinearGradient(
                colors: light
                    ? [Color(white: 0.96), Color(white: 0.90)]
                    : (glass
                        ? [Color(red: 0.13, green: 0.15, blue: 0.22), Color(red: 0.06, green: 0.07, blue: 0.11)]
                        : [Color(red: 0.07, green: 0.08, blue: 0.11), Color(red: 0.03, green: 0.04, blue: 0.06)]),
                startPoint: .top,
                endPoint: .bottom
            ),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(glass ? 0.14 : 0), Color.clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
                .padding(1)
        )
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: light
                        ? [Color.white.opacity(0.9), Color.black.opacity(0.14)]
                        : [Color.white.opacity(glass ? 0.28 : 0.20), Color.white.opacity(0.06)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.75
            )
        )
        .accessibilityHidden(true)
    }

    private static func makeCurvePath(
        offsets: [Double],
        insetX: CGFloat,
        width: CGFloat,
        midY: CGFloat,
        maxAmp: CGFloat
    ) -> Path {
        var path = Path()
        guard offsets.count > 1 else { return path }
        let denom = CGFloat(offsets.count - 1)
        for (i, v) in offsets.enumerated() {
            let x = insetX + (CGFloat(i) / denom) * width
            let y = midY - CGFloat(v) * maxAmp
            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        return path
    }
}

private struct SilkWaveSurface: NSViewRepresentable {
    let meter: IndicatorLevelMeter
    let source: IndicatorPresentationState.Source
    let processing: Bool
    let lightMode: Bool
    let reduceMotion: Bool

    func makeNSView(context: Context) -> SilkWaveNSView {
        SilkWaveNSView(frame: .zero)
    }

    func updateNSView(_ view: SilkWaveNSView, context: Context) {
        view.processing = processing
        view.lightMode = lightMode
        view.reduceMotion = reduceMotion
        view.sample = { [meter, source] in
            capsuleIntensitySample(meter: meter, source: source)
        }
        view.applyPalette()
    }

    static func dismantleNSView(_ view: SilkWaveNSView, coordinator: Coordinator) {
        view.stop()
    }
}

private final class SilkWaveNSView: NSView {
    var sample: () -> Double = { 0 }
    var processing = false
    var lightMode = false
    var reduceMotion = false

    private var motion = SilkWaveMotion()
    private var link: CADisplayLink?
    private var previousTime = 0.0

    private let axisLayer = CAShapeLayer()
    private let envelopeFillLayer = CAShapeLayer()
    private let secondaryLayer = CAShapeLayer()
    private let primaryLayer = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        guard let root = layer else { return }

        axisLayer.fillColor = nil
        axisLayer.lineWidth = 0.65
        root.addSublayer(axisLayer)

        envelopeFillLayer.strokeColor = nil
        root.addSublayer(envelopeFillLayer)

        secondaryLayer.fillColor = nil
        secondaryLayer.lineWidth = 1.35
        secondaryLayer.lineCap = .round
        secondaryLayer.lineJoin = .round
        root.addSublayer(secondaryLayer)

        primaryLayer.fillColor = nil
        primaryLayer.lineWidth = 1.65
        primaryLayer.lineCap = .round
        primaryLayer.lineJoin = .round
        primaryLayer.shadowOffset = .zero
        primaryLayer.shadowRadius = 3.0
        root.addSublayer(primaryLayer)

        applyPalette()
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func applyPalette() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if lightMode {
            axisLayer.strokeColor = NSColor.black.withAlphaComponent(0.09).cgColor
            envelopeFillLayer.fillColor = NSColor(srgbRed: 0.16, green: 0.48, blue: 0.94, alpha: 0.10).cgColor
            secondaryLayer.strokeColor = NSColor(srgbRed: 0.18, green: 0.50, blue: 0.95, alpha: 0.36).cgColor
            primaryLayer.strokeColor = NSColor(srgbRed: 0.10, green: 0.13, blue: 0.22, alpha: 0.95).cgColor
            primaryLayer.shadowColor = NSColor(srgbRed: 0.20, green: 0.46, blue: 0.95, alpha: 0.35).cgColor
            primaryLayer.shadowOpacity = 0.35
        } else {
            axisLayer.strokeColor = NSColor.white.withAlphaComponent(0.11).cgColor
            envelopeFillLayer.fillColor = NSColor(srgbRed: 0.56, green: 0.80, blue: 1.00, alpha: 0.12).cgColor
            secondaryLayer.strokeColor = NSColor(srgbRed: 0.58, green: 0.82, blue: 1.00, alpha: 0.40).cgColor
            primaryLayer.strokeColor = NSColor.white.withAlphaComponent(0.96).cgColor
            primaryLayer.shadowColor = NSColor(srgbRed: 0.68, green: 0.88, blue: 1.00, alpha: 1.0).cgColor
            primaryLayer.shadowOpacity = 0.55
        }
        CATransaction.commit()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        stop()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: window)
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(updatePlayback),
                name: NSWindow.didChangeOcclusionStateNotification,
                object: window
            )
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
        display.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link = display
        display.add(to: .main, forMode: .common)
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ display: CADisplayLink) {
        let now = display.targetTimestamp
        motion.advance(
            intensity: sample(),
            elapsed: now - previousTime,
            processing: processing,
            reduceMotion: reduceMotion
        )
        previousTime = now
        renderPaths()
    }

    override func layout() {
        super.layout()
        renderPaths()
    }

    private func renderPaths() {
        guard bounds.width > 2, bounds.height > 2 else { return }
        let midY = bounds.midY
        let maxAmp = bounds.height * 0.42

        let axis = CGMutablePath()
        axis.move(to: CGPoint(x: bounds.minX, y: midY))
        axis.addLine(to: CGPoint(x: bounds.maxX, y: midY))

        let primary = buildCGPath(offsets: motion.primaryOffsets(processing: processing), midY: midY, maxAmp: maxAmp, closeToAxis: false)
        let filled = buildCGPath(offsets: motion.primaryOffsets(processing: processing), midY: midY, maxAmp: maxAmp, closeToAxis: true)
        let secondary = buildCGPath(offsets: motion.secondaryOffsets(processing: processing), midY: midY, maxAmp: maxAmp, closeToAxis: false)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        axisLayer.path = axis
        envelopeFillLayer.path = filled
        secondaryLayer.path = secondary
        primaryLayer.path = primary
        CATransaction.commit()
    }

    private func buildCGPath(
        offsets: [Double],
        midY: CGFloat,
        maxAmp: CGFloat,
        closeToAxis: Bool
    ) -> CGPath {
        let path = CGMutablePath()
        guard offsets.count > 1 else { return path }
        let denom = CGFloat(offsets.count - 1)

        if closeToAxis {
            path.move(to: CGPoint(x: bounds.minX, y: midY))
        }
        for (i, value) in offsets.enumerated() {
            let x = bounds.minX + (CGFloat(i) / denom) * bounds.width
            let y = midY + CGFloat(value) * maxAmp
            if i == 0 && !closeToAxis {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        if closeToAxis {
            path.addLine(to: CGPoint(x: bounds.maxX, y: midY))
            path.closeSubpath()
        }
        return path
    }
}

// MARK: - 4. Orbital Halo Ripple Dots Capsule

struct HaloCapsuleView: View {
    let presentation: IndicatorPresentationData
    let theme: IndicatorTheme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var usesLightPalette: Bool {
        theme == .light
    }

    var body: some View {
        StudioCapsuleShell(
            width: HaloDotsMotion.width,
            height: HaloDotsMotion.height,
            theme: theme,
            isDarkSurface: !usesLightPalette,
            borderGradient: nil
        ) {
            HaloDotsSurface(
                meter: presentation.levelMeter,
                source: presentation.source,
                processing: presentation.state != .recording,
                lightMode: usesLightPalette,
                reduceMotion: reduceMotion
            )
            .id(presentation.source)
        }
    }

    static func thumbnail(theme: IndicatorTheme, colorScheme: ColorScheme) -> some View {
        let light = theme == .light
        let glass = theme == .glass
        // Smooth flowing ripple crest across the 9 constellation dots.
        let previewOffsets: [Double] = [0.2, 1.3, 2.3, 1.1, -0.8, -2.2, -1.5, -0.3, 0.5]
        return Canvas { context, size in
            let frames = HaloDotsMotion.dotFrames(
                levels: HaloDotsMotion.previewLevels,
                verticalOffsets: previewOffsets,
                in: CGRect(origin: .zero, size: size)
            )
            for (i, rect) in frames.enumerated() {
                let dist = Double(abs(i - HaloDotsMotion.centerIndex)) / Double(HaloDotsMotion.centerIndex)
                let color = haloDotColor(distanceRatio: dist, lightMode: light)
                let glowRect = rect.insetBy(dx: -2.0, dy: -2.0)
                context.fill(Path(ellipseIn: glowRect), with: .color(color.opacity(light ? 0.18 : 0.34)))
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
        .frame(width: 76, height: 28)
        .background(
            LinearGradient(
                colors: light
                    ? [Color(white: 0.96), Color(white: 0.90)]
                    : (glass
                        ? [Color(red: 0.13, green: 0.14, blue: 0.23), Color(red: 0.05, green: 0.06, blue: 0.11)]
                        : [Color(red: 0.07, green: 0.08, blue: 0.12), Color(red: 0.03, green: 0.04, blue: 0.06)]),
                startPoint: .top,
                endPoint: .bottom
            ),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(glass ? 0.14 : 0), Color.clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
                .padding(1)
        )
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: light
                        ? [Color.white.opacity(0.9), Color.black.opacity(0.14)]
                        : [Color.white.opacity(glass ? 0.28 : 0.20), Color.white.opacity(0.06)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.75
            )
        )
        .accessibilityHidden(true)
    }

    fileprivate static func haloDotColor(distanceRatio: Double, lightMode: Bool) -> Color {
        if lightMode {
            // Deep cobalt center tapering to indigo-slate wings.
            return Color(
                red: 0.14 + 0.24 * distanceRatio,
                green: 0.34 - 0.08 * distanceRatio,
                blue: 0.90 - 0.10 * distanceRatio
            )
        } else {
            // Luminous pearl-cyan center tapering to soft iris-lavender wings.
            return Color(
                red: 0.92 - 0.20 * distanceRatio,
                green: 0.97 - 0.24 * distanceRatio,
                blue: 1.00
            )
        }
    }
}

private struct HaloDotsSurface: NSViewRepresentable {
    let meter: IndicatorLevelMeter
    let source: IndicatorPresentationState.Source
    let processing: Bool
    let lightMode: Bool
    let reduceMotion: Bool

    func makeNSView(context: Context) -> HaloDotsNSView {
        HaloDotsNSView(frame: .zero)
    }

    func updateNSView(_ view: HaloDotsNSView, context: Context) {
        view.processing = processing
        view.lightMode = lightMode
        view.reduceMotion = reduceMotion
        view.sample = { [meter, source] in
            capsuleIntensitySample(meter: meter, source: source)
        }
        view.applyPalette()
    }

    static func dismantleNSView(_ view: HaloDotsNSView, coordinator: Coordinator) {
        view.stop()
    }
}

private final class HaloDotsNSView: NSView {
    var sample: () -> Double = { 0 }
    var processing = false
    var lightMode = false
    var reduceMotion = false

    private var motion = HaloDotsMotion()
    private var link: CADisplayLink?
    private var previousTime = 0.0

    private let glowLayers = (0..<HaloDotsMotion.count).map { _ in CALayer() }
    private let dotLayers = (0..<HaloDotsMotion.count).map { _ in CALayer() }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        guard let root = layer else { return }
        for i in 0..<HaloDotsMotion.count {
            root.addSublayer(glowLayers[i])
            root.addSublayer(dotLayers[i])
        }
        applyPalette()
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func applyPalette() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for i in 0..<HaloDotsMotion.count {
            let dist = Double(abs(i - HaloDotsMotion.centerIndex)) / Double(HaloDotsMotion.centerIndex)
            let nsColor = NSColor(HaloCapsuleView.haloDotColor(distanceRatio: dist, lightMode: lightMode)).cgColor
            dotLayers[i].backgroundColor = nsColor
            glowLayers[i].backgroundColor = nsColor
        }
        CATransaction.commit()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        stop()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: window)
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(updatePlayback),
                name: NSWindow.didChangeOcclusionStateNotification,
                object: window
            )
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
        display.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link = display
        display.add(to: .main, forMode: .common)
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ display: CADisplayLink) {
        let now = display.targetTimestamp
        motion.advance(
            intensity: sample(),
            elapsed: now - previousTime,
            processing: processing,
            reduceMotion: reduceMotion
        )
        previousTime = now
        renderDots()
    }

    override func layout() {
        super.layout()
        renderDots()
    }

    private func renderDots() {
        guard bounds.width > 1, bounds.height > 1 else { return }
        let frames = HaloDotsMotion.dotFrames(
            levels: motion.levels,
            verticalOffsets: motion.verticalOffsets,
            in: bounds
        )
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for i in 0..<HaloDotsMotion.count {
            let rect = frames[i]
            let level = motion.levels[i]
            dotLayers[i].frame = rect
            dotLayers[i].cornerRadius = rect.width / 2
            dotLayers[i].opacity = Float(0.55 + 0.45 * level)

            let haloInset = -(1.8 + 2.2 * level)
            let glowRect = rect.insetBy(dx: haloInset, dy: haloInset)
            glowLayers[i].frame = glowRect
            glowLayers[i].cornerRadius = glowRect.width / 2
            glowLayers[i].opacity = Float(level * (lightMode ? 0.16 : 0.28))
        }
        CATransaction.commit()
    }
}
