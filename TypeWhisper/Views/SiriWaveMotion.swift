import Foundation

/// Frame-rate independent envelope shared by every live wave.
struct SiriWaveMotion {
    enum Sample {
        case input(Float)
        case processing
        case preview
    }

    private(set) var phase: Float = 0
    private(set) var level: Float = 0

    mutating func advance(sample: Sample, elapsed: Float, animate: Bool) {
        let delta = min(0.1, max(0, elapsed))
        switch sample {
        case .preview:
            level = 0.85
            if !animate { phase = 0.8 }
        case .processing:
            smooth(toward: 0.22, delta: delta)
        case .input(let raw):
            let target = raw.isFinite ? sqrt(min(1, max(0, (raw - 0.02) * 1.4))) : 0
            smooth(toward: target, delta: delta)
        }
        if animate { phase += delta * (0.55 + level) }
    }

    private mutating func smooth(toward target: Float, delta: Float) {
        let timeConstant: Float = target > level ? 0.035 : 0.13
        level += (target - level) * (1 - exp(-delta / timeConstant))
    }
}
