import XCTest
@testable import TypeWhisper

final class SiriWaveMotionTests: XCTestCase {
    func testAttackIsFasterThanReleaseAndSilenceSettles() {
        var wave = SiriWaveMotion()
        wave.advance(sample: .input(1), elapsed: 0.05, animate: true)
        let peak = wave.level
        XCTAssertGreaterThan(peak, 0.7)
        wave.advance(sample: .input(0.02), elapsed: 0.05, animate: true)
        XCTAssertLessThan(wave.level, peak)
        XCTAssertGreaterThan(wave.level, peak / 2)
        for _ in 0..<12 { wave.advance(sample: .input(0), elapsed: 0.1, animate: true) }
        XCTAssertEqual(wave.level, 0, accuracy: 0.001)
    }

    func testInvalidInputCannotPoisonTheNextFrame() {
        var wave = SiriWaveMotion()
        for value in [Float.nan, .infinity, -1, 0.02] {
            wave.advance(sample: .input(value), elapsed: 0.1, animate: true)
            XCTAssertEqual(wave.level, 0)
        }
        wave.advance(sample: .input(10), elapsed: 10, animate: true)
        XCTAssertTrue((0.9...1).contains(wave.level))
        XCTAssertTrue(wave.phase.isFinite)
    }

    func testReduceMotionKeepsAudioFeedbackWithoutDrift() {
        var wave = SiriWaveMotion()
        wave.advance(sample: .input(0.6), elapsed: 0.05, animate: false)
        XCTAssertGreaterThan(wave.level, 0)
        XCTAssertEqual(wave.phase, 0)
        for _ in 0..<12 { wave.advance(sample: .processing, elapsed: 0.1, animate: false) }
        XCTAssertEqual(wave.level, 0.22, accuracy: 0.001)
        XCTAssertEqual(wave.phase, 0)
    }

    func testPreviewRestoresTheSameStillAfterHover() {
        var wave = SiriWaveMotion()
        wave.advance(sample: .preview, elapsed: 0, animate: false)
        let still = wave
        wave.advance(sample: .preview, elapsed: 0.1, animate: true)
        XCTAssertGreaterThan(wave.phase, still.phase)
        wave.advance(sample: .preview, elapsed: 0.1, animate: false)
        XCTAssertEqual(wave.phase, still.phase)
        XCTAssertEqual(wave.level, still.level)
    }
}
