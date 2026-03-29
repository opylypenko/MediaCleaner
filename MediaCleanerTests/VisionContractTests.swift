//
//  VisionContractTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import XCTest
import Photos
@testable import MediaCleaner

/// Integration-style tests for the scanner and Vision service contract.
final class VisionContractTests: XCTestCase {
    func testAnalyzeDefaultConvenienceUsesExpectedThresholdAndPairsLimit() async {
        let spy = VisionDetectorSpy(report: makeReport())
        let assets: [PHAsset] = []

        _ = await spy.analyze(in: assets)

        let invocation = await spy.lastInvocation
        XCTAssertNotNil(invocation)
        XCTAssertEqual(Double(invocation?.similarityThreshold ?? -1), 0.12, accuracy: 0.0001)
        XCTAssertEqual(invocation?.closestPairsLimit, 8)
        XCTAssertEqual(invocation?.assetsCount, 0)
    }

    func testFindDuplicateGroupsConvenienceUsesClosestPairsLimitZero() async {
        let expectedIdentifiers = ["a", "b"]
        let expectedAverageDistance: Float = 0.04
        let expectedGroup = DuplicateGroup(
            id: "g1",
            localIdentifiers: expectedIdentifiers,
            averageDistance: expectedAverageDistance,
            mostRecentCreationDate: nil,
            mostRecentIdentifier: expectedIdentifiers.first,
            recommendedKeepIdentifier: expectedIdentifiers.first
        )
        let spy = VisionDetectorSpy(report: makeReport(duplicateGroups: [expectedGroup]))
        let assets: [PHAsset] = []

        let result = await spy.findDuplicateGroups(in: assets, similarityThreshold: 0.18)
        let actualIdentifiers = result.first?.localIdentifiers ?? []
        let actualAverageDistance = result.first?.averageDistance ?? -1

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(actualIdentifiers, expectedIdentifiers)
        XCTAssertEqual(actualAverageDistance, expectedAverageDistance, accuracy: 0.0001)

        let invocation = await spy.lastInvocation
        XCTAssertNotNil(invocation)
        XCTAssertEqual(Double(invocation?.similarityThreshold ?? -1), 0.18, accuracy: 0.0001)
        XCTAssertEqual(invocation?.closestPairsLimit, 0)
    }

    func testVisionScanReportReductionMetrics() {
        let report = makeReport(
            naivePairCount: 1000,
            candidatePairCount: 250,
            comparedPairCount: 180
        )

        XCTAssertEqual(report.preFilterReductionPercent, 75.0, accuracy: 0.0001)
        XCTAssertEqual(report.endToEndReductionPercent, 82.0, accuracy: 0.0001)
    }

    private func makeReport(
        duplicateGroups: [DuplicateGroup] = [],
        naivePairCount: Int = 0,
        candidatePairCount: Int = 0,
        comparedPairCount: Int = 0
    ) -> VisionScanReport {
        VisionScanReport(
            inputAssetCount: 0,
            candidateAssetCount: 0,
            processedAssetCount: 0,
            skippedAssetCount: 0,
            bucketCount: 0,
            nonSingletonBucketCount: 0,
            sliceCount: 0,
            naivePairCount: naivePairCount,
            candidatePairCount: candidatePairCount,
            comparedPairCount: comparedPairCount,
            threshold: 0.12,
            bucketingSeconds: 0.01,
            extractionSeconds: 0.02,
            requestImageSeconds: 0.01,
            featurePrintSeconds: 0.01,
            qualitySeconds: 0.01,
            qualityRequestImageSeconds: 0.005,
            qualityScoringSeconds: 0.005,
            failedExtractionCount: 0,
            comparisonSeconds: 0.03,
            elapsedSeconds: 0.06,
            duplicateGroups: duplicateGroups,
            closestPairs: []
        )
    }
}

/// Test double that records detector calls and returns scripted results.
private actor VisionDetectorSpy: VisionDuplicateDetecting {
    struct Invocation {
        let assetsCount: Int
        let similarityThreshold: Float
        let closestPairsLimit: Int
    }

    private(set) var lastInvocation: Invocation?
    private let report: VisionScanReport

    init(report: VisionScanReport) {
        self.report = report
    }

    func analyze(
        in assets: [PHAsset],
        similarityThreshold: Float,
        closestPairsLimit: Int,
        progress _: (@MainActor @Sendable (VisionScanProgress) -> Void)?,
        partialGroups _: (@MainActor @Sendable ([DuplicateGroup]) -> Void)?
    ) async -> VisionScanReport {
        lastInvocation = Invocation(
            assetsCount: assets.count,
            similarityThreshold: similarityThreshold,
            closestPairsLimit: closestPairsLimit
        )
        return report
    }
}
