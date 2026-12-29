import CoreGraphics
import XCTest
@testable import TypeWhisper

final class CapsuleStudioMotionTests: XCTestCase {
    // MARK: - BraunVUMotion

    func testBraunSegmentLayoutStaysWithinBounds() {
        let bounds = CGRect(x: 0, y: 0, width: BraunVUMotion.width, height: BraunVUMotion.height)
        let frames = BraunVUMotion.segmentFrames(in: bounds)
        XCTAssertEqual(frames.count, BraunVUMotion.segmentCount)
        XCTAssertTrue(frames.allSatisfy { bounds.contains($0) })
        for i in 1..<frames.count {
            XCTAssertGreaterThan(frames[i].minX, frames[i - 1].maxX)
        }
    }

    func testBraunPeakHoldRemainsThenDecays() {
        var vu = BraunVUMotion()
        for _ in 0..<25 {
            vu.advance(intensity: 0.92, elapsed: 1.0 / 60.0, processing: false, reduceMotion: false)
        }
        let highPeak = vu.peakIndex
        XCTAssertNotNil(highPeak)
        XCTAssertGreaterThanOrEqual(highPeak ?? 0, 8)

        // During hold window (0.2s < 0.42s), peak index stays latched even in silence.
        for _ in 0..<12 {
            vu.advance(intensity: 0, elapsed: 1.0 / 60.0, processing: false, reduceMotion: false)
        }
        XCTAssertEqual(vu.peakIndex, highPeak)

        // After extended silence, peak decays back to nil and all segments dim.
        for _ in 0..<120 {
            vu.advance(intensity: 0, elapsed: 1.0 / 60.0, processing: false, reduceMotion: false)
        }
        XCTAssertNil(vu.peakIndex)
        XCTAssertTrue(vu.segmentIntensities.allSatisfy { $0 < 0.01 })
    }

    func testBraunProcessingSweepAndNaNSafety() {
        var vu = BraunVUMotion()
        vu.advance(intensity: .nan, elapsed: 1.0 / 60.0, processing: false, reduceMotion: false)
        XCTAssertTrue(vu.segmentIntensities.allSatisfy { (0...1).contains($0) })

        vu.advance(intensity: 0, elapsed: 0.2, processing: true, reduceMotion: true)
        XCTAssertEqual(vu.segmentIntensities[5], 0.65, accuracy: 0.001)
        XCTAssertEqual(vu.segmentIntensities[0], 0, accuracy: 0.001)
    }

    // MARK: - SilkWaveMotion

    func testSilkCurveTapersToZeroAtBothEnds() {
        var silk = SilkWaveMotion()
        for _ in 0..<30 {
            silk.advance(intensity: 1.0, elapsed: 1.0 / 60.0, processing: false, reduceMotion: false)
        }
        let primary = silk.primaryOffsets()
        let secondary = silk.secondaryOffsets()
        XCTAssertEqual(primary.count, SilkWaveMotion.sampleCount)
        XCTAssertEqual(secondary.count, SilkWaveMotion.sampleCount)
        XCTAssertEqual(primary.first ?? 1, 0, accuracy: 0.001)
        XCTAssertEqual(primary.last ?? 1, 0, accuracy: 0.001)
        XCTAssertTrue(primary.allSatisfy { (-1...1).contains($0) })
        XCTAssertGreaterThan(primary.map(abs).max() ?? 0, 0.35)
    }

    func testSilkReduceMotionStopsPhaseDriftButKeepsEnvelope() {
        var silk = SilkWaveMotion()
        let initialPhase = silk.phase
        silk.advance(intensity: 0.9, elapsed: 0.05, processing: false, reduceMotion: true)
        XCTAssertEqual(silk.phase, initialPhase)
        XCTAssertGreaterThan(silk.envelope, 0.5)
    }

    // MARK: - HaloDotsMotion

    func testHaloRipplePropagatesOutwardFromCenter() {
        var halo = HaloDotsMotion()
        halo.advance(intensity: 1.0, elapsed: 1.0 / 60.0, processing: false, reduceMotion: false)
        XCTAssertGreaterThan(halo.levels[HaloDotsMotion.centerIndex], halo.levels[0])

        let bounds = CGRect(x: 0, y: 0, width: HaloDotsMotion.width, height: HaloDotsMotion.height)
        let frames = HaloDotsMotion.dotFrames(
            levels: halo.levels,
            verticalOffsets: halo.verticalOffsets,
            in: bounds
        )
        XCTAssertEqual(frames.count, HaloDotsMotion.count)
        XCTAssertTrue(frames.allSatisfy { bounds.contains($0) })
    }

    func testHaloProcessingAndBoundedLevels() {
        var halo = HaloDotsMotion()
        for _ in 0..<60 {
            halo.advance(intensity: 1.0, elapsed: 1.0 / 60.0, processing: true, reduceMotion: false)
            XCTAssertTrue(halo.levels.allSatisfy { (0...1).contains($0) })
        }
        for _ in 0..<30 {
            halo.advance(intensity: .infinity, elapsed: 1.0 / 60.0, processing: false, reduceMotion: false)
            XCTAssertTrue(halo.levels.allSatisfy { (0...1).contains($0) })
        }
    }

    // MARK: - IndicatorPreviewSession

    @MainActor
    func testIndicatorPreviewSessionToggleAndResignActiveAutoStop() {
        let session = IndicatorPreviewSession.shared
        session.stop(reason: "testSetup")
        XCTAssertFalse(session.isActive)

        session.toggle()
        XCTAssertTrue(session.isActive)

        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        XCTAssertFalse(session.isActive)
        XCTAssertEqual(session.audioLevel, 0)
        XCTAssertEqual(session.recordingDuration, 0)
        XCTAssertEqual(session.partialText, "")

        session.toggle()
        XCTAssertTrue(session.isActive)
        session.toggle()
        XCTAssertFalse(session.isActive)
    }
}
