//
//  ScannerProgressMapperTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Verifies mapping from raw scan progress into UI-friendly labels.
final class ScannerProgressMapperTests: XCTestCase {
    private let weights = ScannerProgressWeights(
        indexing: 0.01,
        prefiltering: 0.01,
        extracting: 0.92,
        comparing: 0.05,
        finalizing: 0.01
    )

    func testIndexingOverallFractionUsesIndexingBand() {
        let progress = AssetIndexingProgress(indexedCount: 25, totalCount: 100)

        XCTAssertEqual(
            ScannerProgressMapper.indexingOverallFraction(for: progress, weights: weights),
            0.0025,
            accuracy: 0.0001
        )
    }

    func testAnalysisOverallFractionUsesCumulativeStageFractions() {
        XCTAssertEqual(
            ScannerProgressMapper.analysisOverallFraction(
                progress: VisionScanProgress(
                    stage: .prefiltering,
                    message: "Pre-filtering assets...",
                    prefiltering: VisionScanPhaseProgress(completed: 1, total: 2),
                    extracting: .pending,
                    comparing: .pending,
                    finalizing: .pending
                ),
                weights: weights
            ),
            0.015,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            ScannerProgressMapper.analysisOverallFraction(
                progress: VisionScanProgress(
                    stage: .processing,
                    message: "Processing photos...",
                    prefiltering: .finished,
                    extracting: VisionScanPhaseProgress(completed: 1, total: 2),
                    comparing: .pending,
                    finalizing: .pending
                ),
                weights: weights
            ),
            0.48,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            ScannerProgressMapper.analysisOverallFraction(
                progress: VisionScanProgress(
                    stage: .processing,
                    message: "Processing photos...",
                    prefiltering: .finished,
                    extracting: .finished,
                    comparing: VisionScanPhaseProgress(completed: 1, total: 2),
                    finalizing: .pending
                ),
                weights: weights
            ),
            0.965,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            ScannerProgressMapper.analysisOverallFraction(
                progress: VisionScanProgress(
                    stage: .finalizing,
                    message: "Finalizing results...",
                    prefiltering: .finished,
                    extracting: .finished,
                    comparing: .finished,
                    finalizing: VisionScanPhaseProgress(completed: 1, total: 2)
                ),
                weights: weights
            ),
            0.995,
            accuracy: 0.0001
        )
    }

    func testProgressPercentLabelUsesRoundedDownPercent() {
        XCTAssertEqual(
            ScannerProgressMapper.progressPercentLabel(overallFraction: 0.387),
            "38%"
        )
    }

    func testAnalysisUserFacingStatusUsesScreenFriendlyStageTitle() {
        XCTAssertEqual(
            ScannerProgressMapper.analysisUserFacingStatus(
                for: VisionScanProgress(
                    stage: .processing,
                    message: "Processing photos...",
                    prefiltering: .finished,
                    extracting: VisionScanPhaseProgress(completed: 120, total: 600),
                    comparing: VisionScanPhaseProgress(completed: 80, total: 600),
                    finalizing: .pending
                )
            ),
            "Processing photos..."
        )

        XCTAssertEqual(
            ScannerProgressMapper.analysisUserFacingStatus(
                for: VisionScanProgress(
                    stage: .finalizing,
                    message: "Finalizing duplicate groups...",
                    prefiltering: .finished,
                    extracting: .finished,
                    comparing: .finished,
                    finalizing: VisionScanPhaseProgress(completed: 1, total: 1)
                )
            ),
            "Finalizing results..."
        )
    }

    func testIndexingUserFacingStatusUsesScreenFriendlyTitle() {
        XCTAssertEqual(
            ScannerProgressMapper.indexingUserFacingStatus(),
            "Syncing photo index..."
        )
    }
}
