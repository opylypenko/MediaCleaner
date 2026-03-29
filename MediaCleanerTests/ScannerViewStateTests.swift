//
//  ScannerViewStateTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Verifies derived view state used by the scanner screen.
final class ScannerViewStateTests: XCTestCase {
    func testActionCardStateShowsMatchingControlOnlyWhenIdleAndAuthorized() {
        let state = ScannerActionCardState(
            lastScanSummary: nil,
            statusText: "Ready",
            isScanning: false,
            canReadLibrary: true,
            scanOverallProgressFraction: 0,
            matchStrengthLabel: "Balanced",
            similarityThreshold: 0.12,
            showsSettingsAccessFallback: false
        )

        XCTAssertTrue(state.canStartScan)
        XCTAssertTrue(state.showsMatchingControl)
        XCTAssertFalse(state.showsProgress)
        XCTAssertEqual(state.scanButtonTitle, "Scan")
    }

    func testGroupsSectionStateUsesScanningEmptyMessage() {
        let state = ScannerGroupsSectionState(groups: [], isScanning: true)

        XCTAssertTrue(state.isEmpty)
        XCTAssertEqual(state.emptyStateMessage, "Searching for similar photos...")
        XCTAssertFalse(state.showsSortControls)
        XCTAssertFalse(state.showsScanningHint)
    }
}
