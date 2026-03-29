//
//  ScannerScanConfigurationTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Covers derived scan configuration values for different sensitivities.
final class ScannerScanConfigurationTests: XCTestCase {
    func testSimilarityThresholdUsesConfiguredBounds() {
        let configuration = ScannerScanConfiguration.default

        XCTAssertEqual(configuration.similarityThreshold(for: 0), 0.05, accuracy: 0.0001)
        XCTAssertEqual(configuration.similarityThreshold(for: 1), 0.50, accuracy: 0.0001)
    }

    func testSimilarityThresholdClampsOutOfRangeValues() {
        let configuration = ScannerScanConfiguration.default

        XCTAssertEqual(configuration.similarityThreshold(for: -10), 0.05, accuracy: 0.0001)
        XCTAssertEqual(configuration.similarityThreshold(for: 10), 0.50, accuracy: 0.0001)
    }

    func testSimilarityThresholdInterpolatesMatchStrength() {
        let configuration = ScannerScanConfiguration.default

        XCTAssertEqual(configuration.similarityThreshold(for: 0.5), 0.275, accuracy: 0.0001)
    }
}
