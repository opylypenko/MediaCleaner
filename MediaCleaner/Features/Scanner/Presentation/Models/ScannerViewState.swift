//
//  ScannerViewState.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Read-only state used to render the scanner action card.
struct ScannerActionCardState: Sendable {
    let lastScanSummary: ScannerLastScanSummary?
    let statusText: String
    let isScanning: Bool
    let canReadLibrary: Bool
    let scanOverallProgressFraction: Double
    let matchStrengthLabel: String
    let similarityThreshold: Float
    let showsSettingsAccessFallback: Bool

    var scanButtonTitle: String {
        isScanning ? "Scanning..." : "Scan"
    }

    var canStartScan: Bool {
        !isScanning && canReadLibrary
    }

    var showsProgress: Bool {
        isScanning
    }

    var showsStatusText: Bool {
        !statusText.isEmpty
    }

    var scanProgressPercentText: String? {
        guard isScanning else { return nil }
        return ScannerProgressMapper.progressPercentLabel(
            overallFraction: scanOverallProgressFraction
        )
    }

    var showsMatchingControl: Bool {
        !isScanning && canReadLibrary
    }
}

/// Read-only state used to render the duplicate groups section.
struct ScannerGroupsSectionState: Sendable {
    let groups: [DuplicateGroup]
    let isScanning: Bool

    var isEmpty: Bool {
        groups.isEmpty
    }

    var emptyStateMessage: String {
        isScanning
            ? "Searching for similar photos..."
            : "No groups yet. Start a scan to see results."
    }

    var showsSortControls: Bool {
        !groups.isEmpty
    }

    var showsScanningHint: Bool {
        isScanning && !groups.isEmpty
    }
}
