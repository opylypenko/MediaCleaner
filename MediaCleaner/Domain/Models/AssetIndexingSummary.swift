//
//  AssetIndexingSummary.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation

/// Progress payload emitted while asset indexing batches are processed.
struct AssetIndexingProgress: Sendable {
    let indexedCount: Int
    let totalCount: Int

    var fraction: Double {
        guard totalCount > 0 else { return 0 }
        return min(max(Double(indexedCount) / Double(totalCount), 0), 1)
    }
}

/// Summary of a completed asset indexing pass.
struct AssetIndexingSummary: Sendable {
    let totalInputAssets: Int
    let indexedAssets: Int
    let changedAssetCount: Int
    let changedAssetIdentifiers: [String]
    let removedStaleAssets: Int
    let removedStaleAssetIdentifiers: [String]
    let totalIndexedAssetsAfterSync: Int
    let recommendedRescanIdentifiers: [String]
    let batchCount: Int
    let elapsedMilliseconds: Int
}
