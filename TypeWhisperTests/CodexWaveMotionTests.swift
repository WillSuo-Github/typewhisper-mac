import CoreGraphics
import XCTest
@testable import TypeWhisper

final class CodexWaveMotionTests: XCTestCase {
    func testCapsuleGeometry() {
        let bounds = CGRect(x: 0, y: 0, width: 72, height: 30)
        let bars = CodexWaveMotion.frames(for: [0, 0.25, 1, 1, 0.25, 0], in: bounds)
        XCTAssertEqual(bars.map(\.minX), [22.5, 27.5, 32.5, 37.5, 42.5, 47.5])
        XCTAssertTrue(bars.allSatisfy { $0.width == 2 && $0.midY == 15 })
        XCTAssertEqual(bars.first?.height, 3)
        XCTAssertEqual(bars[2].height, 16)
    }

    func testGateAndSaturation() {
        for rms in [Float.nan, .infinity, -1, 0, 0.005] {
            XCTAssertEqual(CodexWaveMotion.intensity(rms: rms), 0)
        }
        XCTAssertEqual(CodexWaveMotion.intensity(rms: 0.083), 0.65975, accuracy: 0.0001)
        XCTAssertEqual(CodexWaveMotion.intensity(rms: 0.8), 1)
    }

    func testOpeningWaveMovesLeftToRightAndSettlesInSilence() {
        var wave = CodexWaveMotion()
        var peaks = [Int]()
        for frame in 1...18 {
            wave.advance(intensity: 0, elapsed: 1.0 / 30, reduceMotion: false)
            if let index = wave.levels.firstIndex(of: wave.levels.max()!), wave.levels[index] > 0.9 {
                peaks.append(index)
            }
            if frame == 3 {
                XCTAssertEqual(wave.levels[0], 1)
                XCTAssertEqual(wave.levels[5], 0)
            }
        }
        XCTAssertEqual(peaks.first, 0)
        XCTAssertEqual(peaks.last, 5)
        XCTAssertTrue(wave.levels.allSatisfy { $0 == 0 })
    }

    func testReducedMotionKeepsAudioEnvelopeWithNoOpeningSweep() {
        var wave = CodexWaveMotion()
        wave.advance(intensity: 0, elapsed: 0.03, reduceMotion: true)
        XCTAssertTrue(wave.levels.allSatisfy { $0 == 0 })
        wave.advance(intensity: 1, elapsed: 0.04, reduceMotion: true)
        let loud = wave.levels[2]
        XCTAssertEqual(loud, 0.8 * (1 - exp(-1.0)), accuracy: 0.0001)
        wave.advance(intensity: 0, elapsed: 0.04, reduceMotion: true)
        XCTAssertEqual(wave.levels[2], loud * exp(-0.25), accuracy: 0.0001)
    }

    func testContinuousSpeechStaysBoundedAndVariesAcrossBars() {
        var wave = CodexWaveMotion()
        for _ in 0..<90 {
            wave.advance(intensity: 1, elapsed: 1.0 / 30, reduceMotion: false)
            XCTAssertTrue(wave.levels.allSatisfy { (0...1).contains($0) })
        }
        XCTAssertEqual(Set(wave.levels).count, 6)
        for _ in 0..<30 {
            wave.advance(intensity: .nan, elapsed: 1.0 / 30, reduceMotion: false)
        }
        XCTAssertTrue(wave.levels.allSatisfy { $0 < 0.003 })
    }
}
