//
//  ScannerScanConfiguration.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Relative weights used to map scan stages into overall progress.
struct ScannerProgressWeights: Sendable {
    let indexing: Double
    let prefiltering: Double
    let extracting: Double
    let comparing: Double
    let finalizing: Double
}

/// Derived scan configuration based on the current matching sensitivity.
struct ScannerScanConfiguration: Sendable {
    let minimumSimilarityThreshold: Float
    let maximumSimilarityThreshold: Float
    let closestPairsLimit: Int
    let indexingBatchSize: Int
    let progress: ScannerProgressWeights
    let incrementalFallbackCoverageThreshold: Double
    let inScanPreviewGroupsLimit: Int
    let finalGroupsLimit: Int
    let finalGroupIdentifiersLimit: Int

    func similarityThreshold(for matchStrength: Double) -> Float {
        let clamped = min(max(matchStrength, 0), 1)
        let thresholdRange = maximumSimilarityThreshold - minimumSimilarityThreshold
        return minimumSimilarityThreshold + Float(clamped) * thresholdRange
    }
}

extension ScannerScanConfiguration {
    static let `default` = ScannerScanConfiguration(
        minimumSimilarityThreshold: 0.05,
        maximumSimilarityThreshold: 0.50,
        closestPairsLimit: 8,
        indexingBatchSize: 300,
        progress: ScannerProgressWeights(
            indexing: 0.01,
            prefiltering: 0.01,
            extracting: 0.92,
            comparing: 0.05,
            finalizing: 0.01
        ),
        incrementalFallbackCoverageThreshold: 0.65,
        inScanPreviewGroupsLimit: 120,
        finalGroupsLimit: 240,
        finalGroupIdentifiersLimit: 60
    )
}
