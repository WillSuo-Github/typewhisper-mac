import CoreGraphics
import Foundation

/// Motion and geometry for the compact, six-column global dictation indicator.
struct CodexWaveMotion {
    static let width: CGFloat = 72
    static let height: CGFloat = 30
    static let count = 6
    static let preview: [Double] = [0.26, 0.6, 0.96, 0.73, 0.42, 0.2]
    private static let weights = [0.64, 0.88, 1, 1, 0.82, 0.58]

    private var time = 0.0
    private var response = Array(repeating: 0.0, count: count)
    private(set) var levels = Array(repeating: 0.0, count: count)

    /// Use the original microphone RMS. TypeWhisper's displayed level has
    /// already been converted to decibels and clips the loudest syllables.
    static func intensity(rms: Float) -> Double {
        guard rms.isFinite else { return 0 }
        return pow(min(1, max(0, (Double(rms) - 0.006) / 0.154)), 0.6)
    }

    static func frames(for levels: [Double], in bounds: CGRect) -> [CGRect] {
        let scale = min(bounds.height / height, bounds.width / width)
        return levels.enumerated().map { index, level in
            let barHeight = (3 + 13 * level) * scale
            let offset = (CGFloat(index) - CGFloat(levels.count - 1) / 2) * 5 * scale
            return CGRect(x: bounds.midX + offset - scale, y: bounds.midY - barHeight / 2,
                          width: 2 * scale, height: barHeight)
        }
    }

    mutating func advance(intensity: Double, elapsed: Double, reduceMotion: Bool) {
        let dt = min(1.0 / 15, max(0, elapsed))
        time += dt
        let strength = intensity.isFinite ? min(1, max(0, intensity)) : 0
        for index in levels.indices {
            let i = Double(index)
            let angle = time * (4.6 + 0.71 * i) + 1.67 * i
            let modulation = reduceMotion ? 0.8 : 0.72 + 0.28 * sin(angle)
            let target = strength * Self.weights[index] * modulation
            let tau = target > response[index] ? 0.04 : 0.16
            response[index] += (target - response[index]) * -expm1(-dt / tau)
            // The one-shot sweep must not feed back into the audio envelope.
            let reveal = reduceMotion ? 0 : Self.reveal(at: time - 0.0275 * i)
            levels[index] = max(reveal, response[index])
        }
    }

    private static func reveal(at age: Double) -> Double {
        switch age {
        case 0..<0.09: return 0.5 - 0.5 * cos(.pi * age / 0.09)
        case 0.09..<0.115: return 1
        case 0.115..<0.265: return 0.5 + 0.5 * cos(.pi * (age - 0.115) / 0.15)
        default: return 0
        }
    }
}
