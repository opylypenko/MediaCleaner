//
//  VisionSliceProcessing.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 29.03.2026.
//

import Foundation
import Photos

/// Aggregated result produced by the slice-analysis stage.
struct VisionDuplicateProcessingResult: Sendable {
    let extractionSeconds: Double
    let comparisonSeconds: Double
    let requestImageSeconds: Double
    let featurePrintSeconds: Double
    let failedExtractionCount: Int
    let processedAssetCount: Int
    let comparedPairCount: Int
    let closestPairs: [VisionPairMatch]
    let finalizedGroups: [DuplicateGroup]
}

/// Runs extract-and-compare work for prefiltered candidate slices.
enum VisionSliceProcessing {
    private struct SliceExtractionResult {
        let entries: [VisionFeaturePrintEntry]
        let attemptedCandidateCount: Int
        let extractedAssetCount: Int
        let elapsedSeconds: Double
        let requestImageSeconds: Double
        let featurePrintSeconds: Double
        let failedAssetCount: Int

        static let empty = SliceExtractionResult(
            entries: [],
            attemptedCandidateCount: 0,
            extractedAssetCount: 0,
            elapsedSeconds: 0,
            requestImageSeconds: 0,
            featurePrintSeconds: 0,
            failedAssetCount: 0
        )
    }

    private struct ProcessingState {
        let extractionTotalCount: Int
        let comparisonTotalCount: Int
        var extractionCompletedCount = 0
        var extractionSeconds: Double = 0
        var extractionRequestImageSeconds: Double = 0
        var extractionFeaturePrintSeconds: Double = 0
        var extractionFailedAssetCount = 0
        var processedAssetCount = 0
        var comparisonCheckedCount = 0
        var comparedPairCount = 0
        var comparisonSeconds: Double = 0
        var closestPairs: [VisionPairMatch] = []
        var finalizedGroups: [DuplicateGroup] = []
        var lastEmittedGroups: [DuplicateGroup] = []
        var nextComparisonProgressEmitCount: Int

        init(
            extractionTotalCount: Int,
            comparisonTotalCount: Int,
            progressEmitInterval: Int
        ) {
            self.extractionTotalCount = extractionTotalCount
            self.comparisonTotalCount = comparisonTotalCount
            nextComparisonProgressEmitCount = progressEmitInterval
        }

        var result: VisionDuplicateProcessingResult {
            VisionDuplicateProcessingResult(
                extractionSeconds: extractionSeconds,
                comparisonSeconds: comparisonSeconds,
                requestImageSeconds: extractionRequestImageSeconds,
                featurePrintSeconds: extractionFeaturePrintSeconds,
                failedExtractionCount: extractionFailedAssetCount,
                processedAssetCount: processedAssetCount,
                comparedPairCount: comparedPairCount,
                closestPairs: closestPairs,
                finalizedGroups: finalizedGroups
            )
        }
    }

    private struct IndexedExtractionAttempt: Sendable {
        let index: Int
        let entry: VisionFeaturePrintEntry?
        let timings: VisionFeaturePrintExtractionTimings
        let failure: VisionFeaturePrintExtractionFailure?
    }

    static func processCandidateSlices(
        _ candidateSlices: [[VisionAssetCandidate]],
        similarityThreshold: Float,
        candidatePairCount: Int,
        closestPairsLimit: Int,
        extractionWorkerCount: Int,
        progressEmitInterval: Int,
        partialGroupsEmitInterval: Int,
        progress: VisionDuplicateProgressHandler?,
        partialGroups: VisionDuplicatePartialGroupsHandler?
    ) async -> VisionDuplicateProcessingResult {
        let extractionTotalCount = candidateSlices.reduce(0) { $0 + $1.count }
        var state = ProcessingState(
            extractionTotalCount: extractionTotalCount,
            comparisonTotalCount: max(candidatePairCount, 1),
            progressEmitInterval: progressEmitInterval
        )

        await emitProcessingProgress(for: state, to: progress)

        guard !candidateSlices.isEmpty else {
            return state.result
        }

        for slice in candidateSlices {
            let extraction = await extractSlice(
                from: slice,
                workerCount: extractionWorkerCount
            )
            await applyExtraction(extraction, to: &state, progress: progress)
            await compareExtractedSlice(
                extraction.entries,
                similarityThreshold: similarityThreshold,
                closestPairsLimit: closestPairsLimit,
                progressEmitInterval: progressEmitInterval,
                partialGroupsEmitInterval: partialGroupsEmitInterval,
                state: &state,
                progress: progress,
                partialGroups: partialGroups
            )
        }

        return state.result
    }

    private static func applyExtraction(
        _ result: SliceExtractionResult,
        to state: inout ProcessingState,
        progress: VisionDuplicateProgressHandler?
    ) async {
        state.extractionCompletedCount += result.attemptedCandidateCount
        state.extractionSeconds += result.elapsedSeconds
        state.extractionRequestImageSeconds += result.requestImageSeconds
        state.extractionFeaturePrintSeconds += result.featurePrintSeconds
        state.extractionFailedAssetCount += result.failedAssetCount
        state.processedAssetCount += result.extractedAssetCount
        await emitProcessingProgress(for: state, to: progress)
    }

    private static func compareExtractedSlice(
        _ extracted: [VisionFeaturePrintEntry],
        similarityThreshold: Float,
        closestPairsLimit: Int,
        progressEmitInterval: Int,
        partialGroupsEmitInterval: Int,
        state: inout ProcessingState,
        progress: VisionDuplicateProgressHandler?,
        partialGroups: VisionDuplicatePartialGroupsHandler?
    ) async {
        guard extracted.count > 1 else { return }

        var localComponents = VisionComponentUnionFind(count: extracted.count)
        let lastPartialEmitComparisonCount = state.comparisonCheckedCount
        let localComparisonStartedAt = Date()
        let comparisonRanges = VisionPairComparison.comparisonRanges(
            total: extracted.count - 1,
            workerCount: 1
        )

        for range in comparisonRanges {
            let chunk = VisionPairComparison.comparePairs(
                in: range,
                extracted: extracted,
                similarityThreshold: similarityThreshold,
                closestPairsLimit: closestPairsLimit
            )

            state.comparisonCheckedCount += chunk.checkedPairCount
            state.comparedPairCount += chunk.comparedPairCount

            for pair in chunk.closestPairs {
                VisionPairComparison.maybeAppendClosestPair(
                    pair,
                    to: &state.closestPairs,
                    limit: closestPairsLimit
                )
            }

            for match in chunk.matches {
                localComponents.union(match.lhsIndex, match.rhsIndex, distance: match.distance)
            }

            while state.nextComparisonProgressEmitCount <= state.comparisonTotalCount,
                  state.comparisonCheckedCount >= state.nextComparisonProgressEmitCount {
                state.nextComparisonProgressEmitCount += progressEmitInterval
                await emitProcessingProgress(for: state, to: progress)
            }
        }
        let comparisonSliceSeconds = Date().timeIntervalSince(localComparisonStartedAt)
        state.comparisonSeconds += comparisonSliceSeconds

        let localGroups = VisionDuplicateGrouping.groups(
            featurePrints: extracted,
            components: localComponents
        )

        let shouldEmitPartial =
            state.comparisonCheckedCount == state.comparisonTotalCount
            || (state.comparisonCheckedCount - lastPartialEmitComparisonCount) >= partialGroupsEmitInterval

        if shouldEmitPartial {
            let provisionalGroups = VisionDuplicateGrouping.sortedGroups(
                state.finalizedGroups + localGroups
            )

            if !provisionalGroups.isEmpty, provisionalGroups != state.lastEmittedGroups {
                await emitPartialGroups(provisionalGroups, to: partialGroups)
                state.lastEmittedGroups = provisionalGroups
            }
        }

        if !localGroups.isEmpty {
            state.finalizedGroups = VisionDuplicateGrouping.sortedGroups(
                state.finalizedGroups + localGroups
            )
            if state.finalizedGroups != state.lastEmittedGroups {
                await emitPartialGroups(state.finalizedGroups, to: partialGroups)
                state.lastEmittedGroups = state.finalizedGroups
            }
        }

        await emitProcessingProgress(for: state, to: progress)
    }

    private static func extractSlice(
        from candidates: [VisionAssetCandidate],
        workerCount: Int
    ) async -> SliceExtractionResult {
        guard !candidates.isEmpty else { return .empty }

        let extractionStartedAt = Date()
        let safeWorkerCount = max(1, min(workerCount, candidates.count))
        var attemptsByIndex = Array<IndexedExtractionAttempt?>(repeating: nil, count: candidates.count)
        var requestImageSeconds: Double = 0
        var featurePrintSeconds: Double = 0
        var failedAssetCount = 0

        await withTaskGroup(of: IndexedExtractionAttempt.self) { group in
            var nextIndexToSchedule = 0

            func scheduleNextAttempt() {
                guard nextIndexToSchedule < candidates.count else { return }
                let index = nextIndexToSchedule
                let candidate = candidates[index]
                nextIndexToSchedule += 1

                group.addTask {
                    let attempt = await VisionFeaturePrintExtractor.extractAttempt(from: candidate.asset)

                    let entry = attempt.extraction.map {
                        VisionFeaturePrintEntry(
                            localIdentifier: candidate.asset.localIdentifier,
                            observation: $0.observation,
                            creationDate: candidate.asset.creationDate
                        )
                    }

                    return IndexedExtractionAttempt(
                        index: index,
                        entry: entry,
                        timings: attempt.timings,
                        failure: attempt.failure
                    )
                }
            }

            for _ in 0..<safeWorkerCount {
                scheduleNextAttempt()
            }

            while let attempt = await group.next() {
                attemptsByIndex[attempt.index] = attempt
                requestImageSeconds += attempt.timings.requestImageSeconds
                featurePrintSeconds += attempt.timings.featurePrintSeconds

                if attempt.failure != nil {
                    failedAssetCount += 1
                }

                scheduleNextAttempt()
            }
        }

        let entries = attemptsByIndex.compactMap(\.?.entry)

        return SliceExtractionResult(
            entries: entries,
            attemptedCandidateCount: candidates.count,
            extractedAssetCount: entries.count,
            elapsedSeconds: Date().timeIntervalSince(extractionStartedAt),
            requestImageSeconds: requestImageSeconds,
            featurePrintSeconds: featurePrintSeconds,
            failedAssetCount: failedAssetCount
        )
    }

    private static func makeProcessingProgress(for state: ProcessingState) -> VisionScanProgress {
        VisionScanProgress(
            stage: .processing,
            message: "Processing photos...",
            prefiltering: .finished,
            extracting: VisionScanPhaseProgress(
                completed: state.extractionCompletedCount,
                total: state.extractionTotalCount
            ),
            comparing: VisionScanPhaseProgress(
                completed: state.comparisonCheckedCount,
                total: state.comparisonTotalCount
            ),
            finalizing: .pending
        )
    }

    private static func emitProgress(
        _ progressValue: VisionScanProgress,
        to progress: VisionDuplicateProgressHandler?
    ) async {
        await progress?(progressValue)
    }

    private static func emitProcessingProgress(
        for state: ProcessingState,
        to progress: VisionDuplicateProgressHandler?
    ) async {
        await emitProgress(
            makeProcessingProgress(for: state),
            to: progress
        )
    }

    private static func emitPartialGroups(
        _ groups: [DuplicateGroup],
        to partialGroups: VisionDuplicatePartialGroupsHandler?
    ) async {
        await partialGroups?(groups)
    }
}
