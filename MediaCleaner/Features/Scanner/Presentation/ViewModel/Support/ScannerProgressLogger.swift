//
//  ScannerProgressLogger.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Throttles and formats scan progress logs for debugging.
final class ScannerProgressLogger {
    private let logger: AppLogChannel
    private var lastLoggedStage: VisionScanProgress.Stage?
    private var lastLoggedProgressPercent = 0

    init(logger: AppLogChannel) {
        self.logger = logger
    }

    func beginScan() {
        lastLoggedStage = nil
        lastLoggedProgressPercent = 0
    }

    func logIfNeeded(_ progress: VisionScanProgress, overallFraction: Double) {
        if lastLoggedStage != progress.stage {
            lastLoggedStage = progress.stage
            lastLoggedProgressPercent = -10
        }

        let percent = Int((overallFraction * 100).rounded(.down))
        let percentStep = progress.stage == .processing ? 5 : 10
        if percent >= lastLoggedProgressPercent + percentStep || percent == 100 {
            lastLoggedProgressPercent = percent
            logger.debug("Scan progress \(percent)%")
        }
    }
}
