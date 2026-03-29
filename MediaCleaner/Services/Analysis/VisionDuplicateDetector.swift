//
//  VisionDuplicateDetector.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation
import Photos

/// Coordinates the full duplicate-detection pipeline on top of Vision.
actor VisionDuplicateDetector: VisionDuplicateDetecting {
    private let largeBucketThreshold = 50
    private let captureWindowMinutes = 10
    private let extractionWorkerCount = 3
    private let qualityWorkerCount = 3
    private let progressEmitInterval = 500
    private let partialGroupsEmitInterval = 1_500
    private let qualityAnalysisDimension = 64

    func analyze(
        in assets: [PHAsset],
        similarityThreshold: Float,
        closestPairsLimit: Int,
        progress: VisionDuplicateProgressHandler?,
        partialGroups: VisionDuplicatePartialGroupsHandler?
    ) async -> VisionScanReport {
        let startedAt = Date()
        let naivePairCount = PairMath.pairCount(for: assets.count)
        await emitProgress(
            makePrefilteringProgress(
                completed: 0,
                total: max(assets.count, 1),
                message: "Pre-filtering assets..."
            ),
            to: progress
        )

        let emptyContext = VisionDuplicateReportContext(
            inputAssetCount: assets.count,
            naivePairCount: naivePairCount,
            threshold: similarityThreshold,
            bucketCount: 0,
            nonSingletonBucketCount: 0,
            sliceCount: 0,
            candidateAssetCount: 0,
            candidatePairCount: 0
        )

        guard assets.count > 1 else {
            return VisionDuplicateScanSupport.makeReport(
                context: emptyContext,
                processedAssetCount: 0,
                comparedPairCount: 0,
                bucketingSeconds: 0,
                extractionSeconds: 0,
                requestImageSeconds: 0,
                featurePrintSeconds: 0,
                qualitySeconds: 0,
                qualityRequestImageSeconds: 0,
                qualityScoringSeconds: 0,
                failedExtractionCount: 0,
                comparisonSeconds: 0,
                elapsedSeconds: Date().timeIntervalSince(startedAt),
                duplicateGroups: [],
                closestPairs: []
            )
        }

        let preFilterResult = VisionDuplicateScanSupport.buildPreFilterResult(
            for: assets,
            captureWindowMinutes: captureWindowMinutes,
            largeBucketThreshold: largeBucketThreshold
        )
        let context = VisionDuplicateReportContext(
            inputAssetCount: assets.count,
            naivePairCount: naivePairCount,
            threshold: similarityThreshold,
            bucketCount: preFilterResult.bucketCount,
            nonSingletonBucketCount: preFilterResult.nonSingletonBucketCount,
            sliceCount: preFilterResult.candidateSlices.count,
            candidateAssetCount: preFilterResult.candidateAssetCount,
            candidatePairCount: preFilterResult.candidatePairCount
        )

        await emitProgress(
            makePrefilteringProgress(
                completed: assets.count,
                total: max(assets.count, 1),
                message: VisionDuplicateScanSupport.preFilterSummaryMessage(for: preFilterResult)
            ),
            to: progress
        )

        guard !preFilterResult.candidateSlices.isEmpty else {
            return VisionDuplicateScanSupport.makeReport(
                context: context,
                processedAssetCount: 0,
                comparedPairCount: 0,
                bucketingSeconds: preFilterResult.bucketingSeconds,
                extractionSeconds: 0,
                requestImageSeconds: 0,
                featurePrintSeconds: 0,
                qualitySeconds: 0,
                qualityRequestImageSeconds: 0,
                qualityScoringSeconds: 0,
                failedExtractionCount: 0,
                comparisonSeconds: 0,
                elapsedSeconds: Date().timeIntervalSince(startedAt),
                duplicateGroups: [],
                closestPairs: []
            )
        }

        let processingResult = await VisionSliceProcessing.processCandidateSlices(
            preFilterResult.candidateSlices,
            similarityThreshold: similarityThreshold,
            candidatePairCount: preFilterResult.candidatePairCount,
            closestPairsLimit: max(closestPairsLimit, 0),
            extractionWorkerCount: extractionWorkerCount,
            progressEmitInterval: progressEmitInterval,
            partialGroupsEmitInterval: partialGroupsEmitInterval,
            progress: progress,
            partialGroups: partialGroups
        )

        guard processingResult.processedAssetCount > 1 else {
            return VisionDuplicateScanSupport.makeReport(
                context: context,
                processedAssetCount: processingResult.processedAssetCount,
                comparedPairCount: processingResult.comparedPairCount,
                bucketingSeconds: preFilterResult.bucketingSeconds,
                extractionSeconds: processingResult.extractionSeconds,
                requestImageSeconds: processingResult.requestImageSeconds,
                featurePrintSeconds: processingResult.featurePrintSeconds,
                qualitySeconds: 0,
                qualityRequestImageSeconds: 0,
                qualityScoringSeconds: 0,
                failedExtractionCount: processingResult.failedExtractionCount,
                comparisonSeconds: processingResult.comparisonSeconds,
                elapsedSeconds: Date().timeIntervalSince(startedAt),
                duplicateGroups: [],
                closestPairs: []
            )
        }

        await emitProgress(
            makeFinalizingProgress(
                completed: 0,
                total: 1,
                message: "Finalizing duplicate groups..."
            ),
            to: progress
        )

        let assetsByIdentifier = Dictionary(uniqueKeysWithValues: assets.map { ($0.localIdentifier, $0) })
        let qualityResult = await VisionGroupQualityScoring.applyKeepRecommendations(
            to: processingResult.finalizedGroups,
            assetsByIdentifier: assetsByIdentifier,
            workerCount: qualityWorkerCount,
            qualityAnalysisDimension: qualityAnalysisDimension
        )
        let finalGroups = VisionDuplicateGrouping.sortedGroups(qualityResult.groups)

        let sortedClosestPairs = processingResult.closestPairs
            .sorted { $0.distance < $1.distance }
            .prefix(max(closestPairsLimit, 0))

        let elapsedSeconds = Date().timeIntervalSince(startedAt)
        let report = VisionDuplicateScanSupport.makeReport(
            context: context,
            processedAssetCount: processingResult.processedAssetCount,
            comparedPairCount: processingResult.comparedPairCount,
            bucketingSeconds: preFilterResult.bucketingSeconds,
            extractionSeconds: processingResult.extractionSeconds,
            requestImageSeconds: processingResult.requestImageSeconds,
            featurePrintSeconds: processingResult.featurePrintSeconds,
            qualitySeconds: qualityResult.elapsedSeconds,
            qualityRequestImageSeconds: qualityResult.requestImageSeconds,
            qualityScoringSeconds: qualityResult.scoringSeconds,
            failedExtractionCount: processingResult.failedExtractionCount,
            comparisonSeconds: processingResult.comparisonSeconds,
            elapsedSeconds: elapsedSeconds,
            duplicateGroups: finalGroups,
            closestPairs: Array(sortedClosestPairs)
        )
        await emitProgress(
            makeFinalizingProgress(
                completed: 1,
                total: 1,
                message: "Scan complete in \(Int((elapsedSeconds * 1_000).rounded())) ms."
            ),
            to: progress
        )
        return report
    }

    private func makePrefilteringProgress(
        completed: Int,
        total: Int,
        message: String
    ) -> VisionScanProgress {
        VisionScanProgress(
            stage: .prefiltering,
            message: message,
            prefiltering: VisionScanPhaseProgress(completed: completed, total: total),
            extracting: .pending,
            comparing: .pending,
            finalizing: .pending
        )
    }

    private func makeFinalizingProgress(
        completed: Int,
        total: Int,
        message: String
    ) -> VisionScanProgress {
        VisionScanProgress(
            stage: .finalizing,
            message: message,
            prefiltering: .finished,
            extracting: .finished,
            comparing: .finished,
            finalizing: VisionScanPhaseProgress(completed: completed, total: total)
        )
    }

    private func emitProgress(
        _ progressValue: VisionScanProgress,
        to progress: VisionDuplicateProgressHandler?
    ) async {
        await progress?(progressValue)
    }
}
