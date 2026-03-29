//
//  AssetIndexingServiceProtocol.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Photos

/// Indexes photo metadata and reports changes since the previous scan.
protocol AssetIndexingServiceProtocol {
    func rebuildIndex(
        with assets: [PHAsset],
        scanSessionID: String,
        batchSize: Int,
        progress: (@MainActor @Sendable (AssetIndexingProgress) -> Void)?
    ) async throws -> AssetIndexingSummary

    func removeFromIndex(localIdentifiers: [String]) async throws -> Int
}

extension AssetIndexingServiceProtocol {
    func rebuildIndex(
        with assets: [PHAsset],
        scanSessionID: String,
        batchSize: Int = 300
    ) async throws -> AssetIndexingSummary {
        try await rebuildIndex(
            with: assets,
            scanSessionID: scanSessionID,
            batchSize: batchSize,
            progress: nil
        )
    }
}
