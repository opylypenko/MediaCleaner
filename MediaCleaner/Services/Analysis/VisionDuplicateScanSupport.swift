//
//  VisionDuplicateScanSupport.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 29.03.2026.
//

import Foundation
import Photos

/// Progress callback used across the Vision duplicate-analysis pipeline.
typealias VisionDuplicateProgressHandler = @MainActor @Sendable (VisionScanProgress) -> Void

/// Partial-group callback used while slice processing is still in flight.
typealias VisionDuplicatePartialGroupsHandler = @MainActor @Sendable ([DuplicateGroup]) -> Void

/// Immutable report inputs gathered before expensive Vision work starts.
struct VisionDuplicateReportContext {
    let inputAssetCount: Int
    let naivePairCount: Int
    let threshold: Float
    let bucketCount: Int
    let nonSingletonBucketCount: Int
    let sliceCount: Int
    let candidateAssetCount: Int
    let candidatePairCount: Int
}

/// Pre-filter output passed into the slice-analysis stage.
struct VisionDuplicatePreFilterResult {
    let candidateSlices: [[VisionAssetCandidate]]
    let candidateAssetCount: Int
    let candidatePairCount: Int
    let bucketCount: Int
    let nonSingletonBucketCount: Int
    let bucketingSeconds: Double
}

/// Builds the detector's prefilter and final report artifacts.
enum VisionDuplicateScanSupport {
    static func buildPreFilterResult(
        for assets: [PHAsset],
        captureWindowMinutes: Int,
        largeBucketThreshold: Int
    ) -> VisionDuplicatePreFilterResult {
        let bucketingStartedAt = Date()
        let candidates = assets.map {
            VisionPreFiltering.candidate(for: $0, captureWindowMinutes: captureWindowMinutes)
        }

        let candidateBuckets = Dictionary(grouping: candidates, by: \.preFilterKey)
        let nonSingletonBuckets = candidateBuckets.values.filter { $0.count > 1 }
        let nonSingletonBucketCount = nonSingletonBuckets.count

        var candidateSlices: [[VisionAssetCandidate]] = []
        candidateSlices.reserveCapacity(nonSingletonBucketCount)

        // Large metadata buckets are split into narrower time-window slices before
        // we pay the cost of feature extraction and pairwise Vision comparison.
        for bucket in nonSingletonBuckets {
            let bucketSlices = VisionPreFiltering.comparisonSlices(
                for: bucket,
                largeBucketThreshold: largeBucketThreshold
            )

            for slice in bucketSlices where slice.count > 1 {
                candidateSlices.append(slice)
            }
        }

        let candidateAssetCount = candidateSlices.reduce(0) { $0 + $1.count }
        let candidatePairCount = candidateSlices.reduce(0) { $0 + PairMath.pairCount(for: $1.count) }

        return VisionDuplicatePreFilterResult(
            candidateSlices: candidateSlices,
            candidateAssetCount: candidateAssetCount,
            candidatePairCount: candidatePairCount,
            bucketCount: candidateBuckets.count,
            nonSingletonBucketCount: nonSingletonBucketCount,
            bucketingSeconds: Date().timeIntervalSince(bucketingStartedAt)
        )
    }

    static func preFilterSummaryMessage(for result: VisionDuplicatePreFilterResult) -> String {
        let topSliceSizes = result.candidateSlices
            .map(\.count)
            .sorted(by: >)
            .prefix(5)
            .map(String.init)
            .joined(separator: ",")

        let topSliceSummary = topSliceSizes.isEmpty ? "[]" : "[\(topSliceSizes)]"
        return "Pre-filter complete. buckets=\(result.bucketCount) nonSingletonBuckets=\(result.nonSingletonBucketCount) slices=\(result.candidateSlices.count) candidateAssets=\(result.candidateAssetCount) candidatePairs=\(result.candidatePairCount) topSliceSizes=\(topSliceSummary)"
    }

    static func makeReport(
        context: VisionDuplicateReportContext,
        processedAssetCount: Int,
        comparedPairCount: Int,
        bucketingSeconds: Double,
        extractionSeconds: Double,
        requestImageSeconds: Double,
        featurePrintSeconds: Double,
        qualitySeconds: Double,
        qualityRequestImageSeconds: Double,
        qualityScoringSeconds: Double,
        failedExtractionCount: Int,
        comparisonSeconds: Double,
        elapsedSeconds: Double,
        duplicateGroups: [DuplicateGroup],
        closestPairs: [VisionPairMatch]
    ) -> VisionScanReport {
        VisionScanReport(
            inputAssetCount: context.inputAssetCount,
            candidateAssetCount: context.candidateAssetCount,
            processedAssetCount: processedAssetCount,
            skippedAssetCount: context.inputAssetCount - processedAssetCount,
            bucketCount: context.bucketCount,
            nonSingletonBucketCount: context.nonSingletonBucketCount,
            sliceCount: context.sliceCount,
            naivePairCount: context.naivePairCount,
            candidatePairCount: context.candidatePairCount,
            comparedPairCount: comparedPairCount,
            threshold: context.threshold,
            bucketingSeconds: bucketingSeconds,
            extractionSeconds: extractionSeconds,
            requestImageSeconds: requestImageSeconds,
            featurePrintSeconds: featurePrintSeconds,
            qualitySeconds: qualitySeconds,
            qualityRequestImageSeconds: qualityRequestImageSeconds,
            qualityScoringSeconds: qualityScoringSeconds,
            failedExtractionCount: failedExtractionCount,
            comparisonSeconds: comparisonSeconds,
            elapsedSeconds: elapsedSeconds,
            duplicateGroups: duplicateGroups,
            closestPairs: closestPairs
        )
    }
}
