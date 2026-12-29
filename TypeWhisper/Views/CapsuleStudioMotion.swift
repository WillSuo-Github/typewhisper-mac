import CoreGraphics
import Foundation

// MARK: - Braun Studio VU Meter Motion

/// Precision hardware-inspired 11-segment LED meter with physical peak-hold decay.
struct BraunVUMotion {
    static let width: CGFloat = 114
    static let height: CGFloat = 32
    static let segmentCount = 11
    static let previewActiveSegments = 7
    static let previewPeakIndex = 9

    private var time = 0.0
    private(set) var envelope = 0.0
    private(set) var peakLevel = 0.0
    private var peakHoldRemaining = 0.0
    private(set) var segmentIntensities = Array(repeating: 0.0, count: segmentCount)
    private(set) var peakIndex: Int?
    private(set) var ledGlow = 0.45

    mutating func advance(intensity: Double, elapsed: Double, processing: Bool, reduceMotion: Bool) {
        let dt = min(1.0 / 15.0, max(0, elapsed))
        time += dt

        if processing {
            envelope = 0
            peakLevel = 0
            peakHoldRemaining = 0
            peakIndex = nil
            ledGlow = reduceMotion ? 0.65 : 0.45 + 0.35 * (0.5 + 0.5 * sin(time * 4.2))

            if reduceMotion {
                for i in 0..<Self.segmentCount {
                    segmentIntensities[i] = (i >= 4 && i <= 6) ? 0.65 : 0
                }
                return
            }

            let sweep = (sin(time * 3.4) * 0.5 + 0.5) * Double(Self.segmentCount - 1)
            for i in 0..<Self.segmentCount {
                let dist = abs(Double(i) - sweep)
                segmentIntensities[i] = max(0, 1.0 - dist / 2.2) * 0.85
            }
            return
        }

        let target = intensity.isFinite ? min(1, max(0, intensity)) : 0
        let tau = target > envelope ? 0.028 : 0.145
        envelope += (target - envelope) * -expm1(-dt / tau)

        // Subtle mechanical needle micro-jitter only while speech is active.
        let micro = (reduceMotion || envelope < 0.04) ? 0 : 0.025 * sin(time * 19.0) * envelope
        let displayLevel = min(1, max(0, envelope + micro))

        // Peak hold with gravity release.
        if displayLevel >= peakLevel {
            peakLevel = displayLevel
            peakHoldRemaining = 0.42
        } else if peakHoldRemaining > 0 {
            peakHoldRemaining = max(0, peakHoldRemaining - dt)
        } else {
            peakLevel = max(displayLevel, peakLevel - dt * 0.88)
        }

        let scaled = displayLevel * Double(Self.segmentCount)
        for i in 0..<Self.segmentCount {
            let fill = min(1, max(0, scaled - Double(i)))
            segmentIntensities[i] = fill
        }

        if peakLevel > 0.08 {
            let idx = min(Self.segmentCount - 1, max(0, Int((peakLevel * Double(Self.segmentCount)).rounded(.down))))
            peakIndex = idx
        } else {
            peakIndex = nil
        }

        let breathe = reduceMotion ? 0.72 : (0.58 + 0.24 * (0.5 + 0.5 * sin(time * 3.2)))
        ledGlow = min(1, max(0.35, breathe + displayLevel * 0.35))
    }

    /// Layout for the 11 precision LED bars inside the right meter bay.
    static func segmentFrames(in bounds: CGRect) -> [CGRect] {
        let scale = min(bounds.height / height, bounds.width / width)
        let barWidth = 2.4 * scale
        let barHeight = 12.0 * scale
        let spacing = 3.2 * scale
        let totalWidth = CGFloat(segmentCount) * barWidth + CGFloat(segmentCount - 1) * spacing
        let leftBayWidth = 26.0 * scale
        let meterAreaStart = bounds.minX + leftBayWidth
        let meterAreaWidth = bounds.width - leftBayWidth - 12.0 * scale
        let startX = meterAreaStart + max(0, (meterAreaWidth - totalWidth) / 2)
        let y = bounds.midY - barHeight / 2

        return (0..<segmentCount).map { i in
            CGRect(
                x: startX + CGFloat(i) * (barWidth + spacing),
                y: y,
                width: barWidth,
                height: barHeight
            )
        }
    }
}

// MARK: - Silk Harmonic Oscilloscope Motion

/// Smooth twin-harmonic oscilloscope curve with Gaussian end-tapering.
struct SilkWaveMotion {
    static let width: CGFloat = 102
    static let height: CGFloat = 32
    static let sampleCount = 56

    private(set) var phase = 0.0
    private(set) var secondaryPhase = 0.0
    private(set) var envelope = 0.0

    mutating func advance(intensity: Double, elapsed: Double, processing: Bool, reduceMotion: Bool) {
        let dt = min(1.0 / 15.0, max(0, elapsed))
        let target: Double
        if processing {
            target = 0.24
        } else {
            target = intensity.isFinite ? min(1, max(0, intensity)) : 0
        }

        let tau = target > envelope ? 0.036 : 0.16
        envelope += (target - envelope) * -expm1(-dt / tau)

        if !reduceMotion {
            let speed = processing ? 2.4 : (2.6 + envelope * 4.8)
            phase += dt * speed
            secondaryPhase += dt * (speed * 0.72)
        }
    }

    /// Evaluates normalized vertical displacements in [-1, 1] across `sampleCount` points.
    func primaryOffsets(processing: Bool = false) -> [Double] {
        Self.evaluateCurve(
            phase: phase,
            amplitude: max(0.035, envelope),
            harmonicMix: processing ? 0.10 : 0.34,
            frequency: processing ? 2.2 : 3.1
        )
    }

    func secondaryOffsets(processing: Bool = false) -> [Double] {
        Self.evaluateCurve(
            phase: -secondaryPhase + 1.35,
            amplitude: max(0.02, envelope * 0.68),
            harmonicMix: processing ? 0.08 : 0.28,
            frequency: processing ? 1.8 : 2.5
        )
    }

    static func previewPrimaryOffsets() -> [Double] {
        evaluateCurve(phase: 0.9, amplitude: 0.84, harmonicMix: 0.34, frequency: 3.1)
    }

    static func previewSecondaryOffsets() -> [Double] {
        evaluateCurve(phase: -0.6 + 1.35, amplitude: 0.56, harmonicMix: 0.28, frequency: 2.5)
    }

    private static func evaluateCurve(
        phase: Double,
        amplitude: Double,
        harmonicMix: Double,
        frequency: Double
    ) -> [Double] {
        let maxIdx = Double(sampleCount - 1)
        return (0..<sampleCount).map { i in
            let u = (Double(i) / maxIdx) * 2.0 - 1.0 // -1 ... +1
            let window = pow(cos(Double.pi * 0.5 * u), 2.2)
            let fundamental = sin(u * Double.pi * frequency + phase)
            let overtone = sin(u * Double.pi * (frequency * 1.85) - phase * 1.35)
            let combined = fundamental * (1.0 - harmonicMix) + overtone * harmonicMix
            return min(1, max(-1, combined * amplitude * window))
        }
    }
}

// MARK: - Orbital Halo Ripple Dots Motion

/// Nine constellation dots where speech energy ripples outward from the center.
struct HaloDotsMotion {
    static let width: CGFloat = 92
    static let height: CGFloat = 32
    static let count = 9
    static let centerIndex = 4
    static let previewLevels: [Double] = [0.16, 0.34, 0.62, 0.86, 1.0, 0.86, 0.62, 0.34, 0.16]

    private static let radialWeights = [0.44, 0.62, 0.82, 0.94, 1.0, 0.94, 0.82, 0.62, 0.44]
    private var time = 0.0
    private var history: [Double] = Array(repeating: 0, count: 24)
    private var historyCursor = 0
    private var smoothedInput = 0.0
    private(set) var levels = Array(repeating: 0.0, count: count)
    private(set) var verticalOffsets = Array(repeating: 0.0, count: count)

    mutating func advance(intensity: Double, elapsed: Double, processing: Bool, reduceMotion: Bool) {
        let dt = min(1.0 / 15.0, max(0, elapsed))
        time += dt

        if processing {
            for i in 0..<Self.count {
                let phase = Double(i) * 0.55 - time * 4.8
                let wave = reduceMotion ? 0.45 : (0.5 + 0.5 * sin(phase))
                levels[i] = 0.18 + wave * 0.58 * Self.radialWeights[i]
                verticalOffsets[i] = reduceMotion ? 0 : sin(phase) * 2.6 * Self.radialWeights[i]
            }
            return
        }

        let target = intensity.isFinite ? min(1, max(0, intensity)) : 0
        let tau = target > smoothedInput ? 0.032 : 0.15
        smoothedInput += (target - smoothedInput) * -expm1(-dt / tau)

        history[historyCursor] = smoothedInput
        let currentIndex = historyCursor
        historyCursor = (historyCursor + 1) % history.count

        for i in 0..<Self.count {
            let distanceFromCenter = abs(i - Self.centerIndex)
            let delaySteps = reduceMotion ? 0 : distanceFromCenter * 2
            let sampleIdx = (currentIndex - delaySteps + history.count * 4) % history.count
            let delayedEnergy = history[sampleIdx] * Self.radialWeights[i]

            let ripple = reduceMotion
                ? 0.0
                : sin(time * 5.2 - Double(distanceFromCenter) * 0.85) * delayedEnergy * 5.4
            let idleBreathe = reduceMotion
                ? 0.08
                : 0.06 + 0.05 * (0.5 + 0.5 * sin(time * 2.2 - Double(distanceFromCenter) * 0.5))

            levels[i] = min(1, max(0, max(idleBreathe, delayedEnergy)))
            verticalOffsets[i] = ripple
        }
    }

    static func dotFrames(
        levels: [Double],
        verticalOffsets: [Double],
        in bounds: CGRect
    ) -> [CGRect] {
        let scale = min(bounds.height / height, bounds.width / width)
        let spacing = 7.4 * scale
        let mid = CGFloat(count - 1) / 2.0

        return (0..<count).map { i in
            let level = i < levels.count ? levels[i] : 0
            let yShift = (i < verticalOffsets.count ? verticalOffsets[i] : 0) * scale
            let baseDiameter = (2.8 + 1.1 * radialWeights[i]) * scale
            let diameter = baseDiameter + CGFloat(level) * 3.1 * scale
            let cx = bounds.midX + (CGFloat(i) - mid) * spacing
            let cy = bounds.midY + CGFloat(yShift)
            return CGRect(
                x: cx - diameter / 2,
                y: cy - diameter / 2,
                width: diameter,
                height: diameter
            )
        }
    }
}
