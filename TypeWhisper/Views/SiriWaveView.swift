import MetalKit
import SwiftUI

/// A nil meter renders one still frame for the style picker.
struct SiriWaveView: View {
    static let capsuleWidth: CGFloat = 104

    let meter: IndicatorLevelMeter?
    let isRecording: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let renderer = WaveRenderer.shared {
            WaveSurface(renderer: renderer, meter: meter, isRecording: isRecording, reduceMotion: reduceMotion)
        } else {
            AudioWaveformView(compact: true) { [meter] in (meter?.level ?? 0.5, false) }
        }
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
    let meter: IndicatorLevelMeter?
    let isRecording: Bool
    let reduceMotion: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.queue.device)
        view.layer?.isOpaque = false
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        view.preferredFramesPerSecond = 60
        view.isPaused = meter == nil
        view.enableSetNeedsDisplay = meter == nil
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        context.coordinator.surface = self
    }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        var surface: WaveSurface
        private var previousTime = CACurrentMediaTime()
        private var phase: Float = 0
        private var level: Float = 0

        init(_ surface: WaveSurface) { self.surface = surface }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
                  let buffer = surface.renderer.queue.makeCommandBuffer(),
                  let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }

            let now = CACurrentMediaTime()
            let delta = Float(min(now - previousTime, 0.1))
            previousTime = now
            if let meter = surface.meter {
                // Sample the existing meter without invalidating the SwiftUI layout.
                let target = surface.isRecording ? sqrt(min(1, max(0, (meter.level - 0.02) * 1.4))) : 0.22
                let timeConstant: Float = target > level ? 0.035 : 0.13
                level += (target - level) * (1 - exp(-delta / timeConstant))
                if !surface.reduceMotion { phase += delta * (0.55 + level) }
            } else {
                level = 0.85
                phase = 0.8
            }

            var uniforms = SIMD4<Float>(Float(drawable.texture.width), Float(drawable.texture.height), phase, level)
            encoder.setRenderPipelineState(surface.renderer.pipeline)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout.size(ofValue: uniforms), index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }
    }
}
