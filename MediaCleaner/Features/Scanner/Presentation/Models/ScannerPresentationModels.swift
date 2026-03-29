//
//  ScannerPresentationModels.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation
import SwiftUI

/// User-facing result of deleting selected assets from a group.
struct ScannerDeletionFeedback: Sendable {
    let didSucceed: Bool
    let removedCount: Int
    let physicallyAffectedCount: Int
    let isDebugSimulation: Bool
    let message: String
}

/// Summary shown for the most recent completed scan.
struct ScannerLastScanSummary: Sendable {
    let groupsCount: Int
    let removablePhotosCount: Int
    let analyzedPhotosCount: Int
    let elapsedMilliseconds: Int
}

/// Sort options exposed by the scanner groups UI.
enum ScannerGroupSortOption: String, CaseIterable, Identifiable {
    case newest
    case largest
    case bestMatch

    var id: String { rawValue }

    var sortOrder: DuplicateGroupSortOrder {
        switch self {
        case .newest:
            return .newest
        case .largest:
            return .largest
        case .bestMatch:
            return .bestMatch
        }
    }

    var title: String {
        switch self {
        case .newest:
            return "Newest"
        case .largest:
            return "Largest"
        case .bestMatch:
            return "Best Match"
        }
    }
}

/// Human-readable quality label for a scanner match score.
struct ScannerMatchQuality {
    let title: String
    let tint: Color
}

func scannerMatchQuality(for averageDistance: Float) -> ScannerMatchQuality {
    switch averageDistance {
    case ..<0.15:
        return ScannerMatchQuality(title: "Great Match", tint: .green)
    case ..<0.3:
        return ScannerMatchQuality(title: "Good Match", tint: .orange)
    default:
        return ScannerMatchQuality(title: "Possible Match", tint: .red)
    }
}
