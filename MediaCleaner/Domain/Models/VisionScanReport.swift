//
//  VisionScanReport.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation

/// Pairwise similarity result produced by the Vision comparison stage.
struct VisionPairMatch: Identifiable, Sendable {
    let leftIdentifier: String
    let rightIdentifier: String
    let distance: Float

    var id: String {
        [leftIdentifier, rightIdentifier].sorted().joined(separator: "|")
    }
}

/// Aggregate result of a Vision duplicate scan.
struct VisionScanReport: Sendable {
    let inputAssetCount: Int
    let candidateAssetCount: Int
    let processedAssetCount: Int
    let skippedAssetCount: Int
    let bucketCount: Int
    let nonSingletonBucketCount: Int
    let sliceCount: Int
    let naivePairCount: Int
    let candidatePairCount: Int
    let comparedPairCount: Int
    let threshold: Float
    let bucketingSeconds: Double
    let extractionSeconds: Double
    let requestImageSeconds: Double
    let featurePrintSeconds: Double
    let qualitySeconds: Double
    let qualityRequestImageSeconds: Double
    let qualityScoringSeconds: Double
    let failedExtractionCount: Int
    let comparisonSeconds: Double
    let elapsedSeconds: Double
    let duplicateGroups: [DuplicateGroup]
    let closestPairs: [VisionPairMatch]

    var bucketingMilliseconds: Int {
        Int((bucketingSeconds * 1_000).rounded())
    }

    var extractionMilliseconds: Int {
        Int((extractionSeconds * 1_000).rounded())
    }

    var comparisonMilliseconds: Int {
        Int((comparisonSeconds * 1_000).rounded())
    }

    var qualityMilliseconds: Int {
        Int((qualitySeconds * 1_000).rounded())
    }

    var requestImageMilliseconds: Int {
        Int((requestImageSeconds * 1_000).rounded())
    }

    var featurePrintMilliseconds: Int {
        Int((featurePrintSeconds * 1_000).rounded())
    }

    var qualityRequestImageMilliseconds: Int {
        Int((qualityRequestImageSeconds * 1_000).rounded())
    }

    var qualityScoringMilliseconds: Int {
        Int((qualityScoringSeconds * 1_000).rounded())
    }

    var extractionWorkSeconds: Double {
        requestImageSeconds + featurePrintSeconds
    }

    var extractionWorkMilliseconds: Int {
        Int((extractionWorkSeconds * 1_000).rounded())
    }

    var extractionOverlapSeconds: Double {
        max(extractionWorkSeconds - extractionSeconds, 0)
    }

    var extractionOverlapMilliseconds: Int {
        Int((extractionOverlapSeconds * 1_000).rounded())
    }

    var extractionParallelGain: Double {
        guard extractionSeconds > 0, extractionWorkSeconds > 0 else { return 1 }
        return extractionWorkSeconds / extractionSeconds
    }

    var qualityWorkSeconds: Double {
        qualityRequestImageSeconds + qualityScoringSeconds
    }

    var qualityWorkMilliseconds: Int {
        Int((qualityWorkSeconds * 1_000).rounded())
    }

    var qualityParallelGain: Double {
        guard qualitySeconds > 0, qualityWorkSeconds > 0 else { return 1 }
        return qualityWorkSeconds / qualitySeconds
    }

    var elapsedMilliseconds: Int {
        Int((elapsedSeconds * 1_000).rounded())
    }

    var bucketTimeShare: Double {
        stageShare(for: bucketingSeconds)
    }

    var extractionTimeShare: Double {
        stageShare(for: extractionSeconds)
    }

    var comparisonTimeShare: Double {
        stageShare(for: comparisonSeconds)
    }

    var qualityTimeShare: Double {
        stageShare(for: qualitySeconds)
    }

    var overheadSeconds: Double {
        max(elapsedSeconds - (bucketingSeconds + extractionSeconds + comparisonSeconds + qualitySeconds), 0)
    }

    var overheadMilliseconds: Int {
        Int((overheadSeconds * 1_000).rounded())
    }

    var overheadTimeShare: Double {
        stageShare(for: overheadSeconds)
    }

    var extractionAssetsPerSecond: Double {
        throughput(units: processedAssetCount, seconds: extractionSeconds)
    }

    var comparisonPairsPerSecond: Double {
        throughput(units: comparedPairCount, seconds: comparisonSeconds)
    }

    var requestImageTimeShareWithinExtraction: Double {
        extractionStageShare(for: requestImageSeconds)
    }

    var featurePrintTimeShareWithinExtraction: Double {
        extractionStageShare(for: featurePrintSeconds)
    }

    var preFilterReductionPercent: Double {
        reductionPercent(from: naivePairCount, to: candidatePairCount)
    }

    var endToEndReductionPercent: Double {
        reductionPercent(from: naivePairCount, to: comparedPairCount)
    }

    private func reductionPercent(from baseline: Int, to current: Int) -> Double {
        guard baseline > 0, current >= 0 else { return 0 }
        let ratio = Double(max(baseline - current, 0)) / Double(baseline)
        return ratio * 100
    }

    private func stageShare(for seconds: Double) -> Double {
        guard elapsedSeconds > 0 else { return 0 }
        return (seconds / elapsedSeconds) * 100
    }

    private func throughput(units: Int, seconds: Double) -> Double {
        guard seconds > 0, units > 0 else { return 0 }
        return Double(units) / seconds
    }

    private func extractionStageShare(for seconds: Double) -> Double {
        guard extractionSeconds > 0 else { return 0 }
        return (seconds / extractionSeconds) * 100
    }

    func replacingDuplicateGroups(_ groups: [DuplicateGroup]) -> VisionScanReport {
        VisionScanReport(
            inputAssetCount: inputAssetCount,
            candidateAssetCount: candidateAssetCount,
            processedAssetCount: processedAssetCount,
            skippedAssetCount: skippedAssetCount,
            bucketCount: bucketCount,
            nonSingletonBucketCount: nonSingletonBucketCount,
            sliceCount: sliceCount,
            naivePairCount: naivePairCount,
            candidatePairCount: candidatePairCount,
            comparedPairCount: comparedPairCount,
            threshold: threshold,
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
            duplicateGroups: groups,
            closestPairs: closestPairs
        )
    }
}
