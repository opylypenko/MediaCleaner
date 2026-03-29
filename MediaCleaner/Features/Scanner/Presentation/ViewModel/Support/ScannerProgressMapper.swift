//
//  ScannerProgressMapper.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Maps low-level scan progress into user-facing labels and fractions.
enum ScannerProgressMapper {
    static func analysisOverallFraction(
        progress: VisionScanProgress,
        weights: ScannerProgressWeights
    ) -> Double {
        weights.indexing
            + (clamped(progress.prefiltering.fraction) * weights.prefiltering)
            + (clamped(progress.extracting.fraction) * weights.extracting)
            + (clamped(progress.comparing.fraction) * weights.comparing)
            + (clamped(progress.finalizing.fraction) * weights.finalizing)
    }

    static func indexingOverallFraction(
        for progress: AssetIndexingProgress,
        weights: ScannerProgressWeights
    ) -> Double {
        progressBand(
            start: 0,
            width: weights.indexing,
            fraction: progress.fraction
        )
    }

    static func progressPercentLabel(overallFraction: Double) -> String {
        let percent = Int((overallFraction * 100).rounded(.down))
        return "\(percent)%"
    }

    static func indexingUserFacingStatus() -> String {
        "Syncing photo index..."
    }

    static func analysisUserFacingStatus(
        for progress: VisionScanProgress
    ) -> String {
        return analysisUserFacingStatus(for: progress.stage)
    }

    static func analysisUserFacingStatus(for stage: VisionScanProgress.Stage) -> String {
        screenTitle(for: stage)
    }

    private static func progressBand(start: Double, width: Double, fraction: Double) -> Double {
        start + (clamped(fraction) * width)
    }

    private static func clamped(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    private static func screenTitle(for stage: VisionScanProgress.Stage) -> String {
        switch stage {
        case .prefiltering:
            return "Pre-filtering assets..."
        case .processing:
            return "Processing photos..."
        case .finalizing:
            return "Finalizing results..."
        }
    }
}
