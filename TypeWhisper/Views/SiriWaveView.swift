import MetalKit
import SwiftUI

/// One Metal surface for live meters, processing and decorative previews.
struct SiriWaveView: View {
    static let capsuleWidth: CGFloat = 104

    enum Source {
        case meter(IndicatorLevelMeter)
        case input(Float)
        case processing
        case preview(animated: Bool = false)

        var isStill: Bool {
            if case .preview(animated: false) = self { return true }
            return false
        }

        @MainActor var sample: SiriWaveMotion.Sample {
            switch self {
            case .meter(let meter): .input(meter.level)
            case .input(let level): .input(level)
            case .processing: .processing
            case .preview: .preview
            }
        }
    }

    let source: Source
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static var levelAccessibilityLabel: String {
        localizedAppText("Microphone level", de: "Mikrofonpegel", ja: "マイクレベル", zh: "麦克风电平")
    }

    static func levelAccessibilityValue(_ level: Float) -> String {
        Double(min(1, max(0, level))).formatted(.percent.precision(.fractionLength(0)))
    }

    var body: some View {
        Group {
            if let renderer = WaveRenderer.shared {
                WaveSurface(renderer: renderer, source: source, reduceMotion: reduceMotion)
            } else {
                // Keep recording status visible even on a display without Metal.
                Circle().fill(.secondary).frame(width: 6, height: 6)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

@MainActor
private final class WaveRenderer {
    static let shared = WaveRenderer()
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "siriFullscreenVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "siriWaveFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }
        self.queue = queue
        self.pipeline = pipeline
    }
}

private struct WaveSurface: NSViewRepresentable {
    let renderer: WaveRenderer
    let source: SiriWaveView.Source
    let reduceMotion: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.queue.device)
        view.layer?.isOpaque = false
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        view.preferredFramesPerSecond = 60
        view.isPaused = source.isStill
        view.enableSetNeedsDisplay = source.isStill
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.surface = self
        if view.isPaused != source.isStill {
            view.enableSetNeedsDisplay = source.isStill
            view.isPaused = source.isStill
            view.needsDisplay = true
        }
    }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        var surface: WaveSurface
        private var previousTime = CACurrentMediaTime()
        private var motion = SiriWaveMotion()

        init(_ surface: WaveSurface) { self.surface = surface }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            // A paused preview needs its first frame even before the window is ordered in.
            if !surface.source.isStill {
                guard view.window?.occlusionState.contains(.visible) == true,
                      !view.isHiddenOrHasHiddenAncestor else { return }
            }
            guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
                  let buffer = surface.renderer.queue.makeCommandBuffer(),
                  let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }

            let now = CACurrentMediaTime()
            motion.advance(
                sample: surface.source.sample,
                elapsed: Float(now - previousTime),
                animate: !surface.reduceMotion && !surface.source.isStill
            )
            previousTime = now
            var uniforms = SIMD4<Float>(
                Float(drawable.texture.width), Float(drawable.texture.height), motion.phase, motion.level
            )
            encoder.setRenderPipelineState(surface.renderer.pipeline)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout.size(ofValue: uniforms), index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }
    }
}
