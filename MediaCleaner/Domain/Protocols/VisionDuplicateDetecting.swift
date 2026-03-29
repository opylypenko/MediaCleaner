//
//  VisionDuplicateDetecting.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Photos

/// Progress payload emitted while Vision analysis is running.
struct VisionScanPhaseProgress: Sendable, Equatable {
    let completed: Int
    let total: Int

    var fraction: Double {
        guard total > 0 else { return 0 }
        return min(max(Double(completed) / Double(total), 0), 1)
    }

    static let pending = VisionScanPhaseProgress(completed: 0, total: 0)
    static let finished = VisionScanPhaseProgress(completed: 1, total: 1)
}

/// Progress payload emitted while Vision analysis is running.
struct VisionScanProgress: Sendable {
    enum Stage: String, Sendable {
        case prefiltering
        case processing
        case finalizing
    }

    let stage: Stage
    let message: String
    let prefiltering: VisionScanPhaseProgress
    let extracting: VisionScanPhaseProgress
    let comparing: VisionScanPhaseProgress
    let finalizing: VisionScanPhaseProgress

    var processing: VisionScanPhaseProgress {
        VisionScanPhaseProgress(
            completed: extracting.completed + comparing.completed,
            total: extracting.total + comparing.total
        )
    }

    var completed: Int {
        activeProgress.completed
    }

    var total: Int {
        activeProgress.total
    }

    var fraction: Double {
        activeProgress.fraction
    }

    var stageLabel: String {
        switch stage {
        case .prefiltering:
            return "Pre-filtering"
        case .processing:
            return "Processing"
        case .finalizing:
            return "Finalizing"
        }
    }

    private var activeProgress: VisionScanPhaseProgress {
        switch stage {
        case .prefiltering:
            return prefiltering
        case .processing:
            return processing
        case .finalizing:
            return finalizing
        }
    }
}

/// Detects similar photos using Vision feature prints.
protocol VisionDuplicateDetecting {
    func analyze(
        in assets: [PHAsset],
        similarityThreshold: Float,
        closestPairsLimit: Int,
        progress: (@MainActor @Sendable (VisionScanProgress) -> Void)?,
        partialGroups: (@MainActor @Sendable ([DuplicateGroup]) -> Void)?
    ) async -> VisionScanReport
}

extension VisionDuplicateDetecting {
    func analyze(
        in assets: [PHAsset],
        similarityThreshold: Float,
        closestPairsLimit: Int
    ) async -> VisionScanReport {
        await analyze(
            in: assets,
            similarityThreshold: similarityThreshold,
            closestPairsLimit: closestPairsLimit,
            progress: nil,
            partialGroups: nil
        )
    }

    func analyze(
        in assets: [PHAsset],
        similarityThreshold: Float,
        closestPairsLimit: Int,
        progress: (@MainActor @Sendable (VisionScanProgress) -> Void)?
    ) async -> VisionScanReport {
        await analyze(
            in: assets,
            similarityThreshold: similarityThreshold,
            closestPairsLimit: closestPairsLimit,
            progress: progress,
            partialGroups: nil
        )
    }

    func analyze(in assets: [PHAsset]) async -> VisionScanReport {
        await analyze(
            in: assets,
            similarityThreshold: 0.12,
            closestPairsLimit: 8
        )
    }

    func findDuplicateGroups(in assets: [PHAsset], similarityThreshold: Float) async -> [DuplicateGroup] {
        await analyze(
            in: assets,
            similarityThreshold: similarityThreshold,
            closestPairsLimit: 0
        ).duplicateGroups
    }

    func findDuplicateGroups(in assets: [PHAsset]) async -> [DuplicateGroup] {
        await findDuplicateGroups(in: assets, similarityThreshold: 0.12)
    }
}
