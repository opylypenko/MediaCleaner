//
//  VisionPreFiltering.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Photos

/// Photo candidate enriched with pre-filtering metadata for Vision analysis.
struct VisionAssetCandidate: @unchecked Sendable {
    let asset: PHAsset
    let preFilterKey: AssetPreFilterKey
    let captureWindowBucket: Int?
}

/// Reduces the comparison set before expensive Vision feature extraction.
enum VisionPreFiltering {
    static func candidate(
        for asset: PHAsset,
        captureWindowMinutes: Int
    ) -> VisionAssetCandidate {
        VisionAssetCandidate(
            asset: asset,
            preFilterKey: AssetPreFilteringSupport.preFilterKey(for: asset),
            captureWindowBucket: AssetPreFilteringSupport.captureWindowBucket(
                for: asset.creationDate,
                windowMinutes: captureWindowMinutes
            )
        )
    }

    static func comparisonSlices(
        for bucket: [VisionAssetCandidate],
        largeBucketThreshold: Int
    ) -> [[VisionAssetCandidate]] {
        guard bucket.count > largeBucketThreshold else { return [bucket] }

        let grouped = Dictionary(grouping: bucket, by: \.captureWindowBucket)
        let slices = grouped.values
            .filter { $0.count > 1 }
            .map(Array.init)

        guard !slices.isEmpty else { return [bucket] }
        return slices
    }
}
