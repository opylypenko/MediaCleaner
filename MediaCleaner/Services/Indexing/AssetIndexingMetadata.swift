//
//  AssetIndexingMetadata.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Photos

/// Stored metadata used to detect whether an asset changed since indexing.
struct AssetIndexingMetadata: Sendable {
    private static let captureWindowMinutes = 10

    let localIdentifier: String
    let creationDate: Date?
    let pixelWidth: Int32
    let pixelHeight: Int32
    let isFavorite: Bool
    let mediaSubtypesRaw: Int64
    let aspectBucket: Int16
    let megaPixelBucket: Int16
    let captureWindowBucket: Int64

    init(asset: PHAsset) {
        localIdentifier = asset.localIdentifier
        creationDate = asset.creationDate
        pixelWidth = Int32(clamping: asset.pixelWidth)
        pixelHeight = Int32(clamping: asset.pixelHeight)
        isFavorite = asset.isFavorite
        mediaSubtypesRaw = Int64(asset.mediaSubtypes.rawValue)
        aspectBucket = Int16(
            clamping: AssetPreFilteringSupport.aspectBucket(
                width: asset.pixelWidth,
                height: asset.pixelHeight
            )
        )
        megaPixelBucket = Int16(
            clamping: AssetPreFilteringSupport.megaPixelBucket(
                width: asset.pixelWidth,
                height: asset.pixelHeight
            )
        )
        captureWindowBucket = Int64(
            AssetPreFilteringSupport.captureWindowBucket(
                for: asset.creationDate,
                windowMinutes: Self.captureWindowMinutes
            ) ?? 0
        )
    }

    var preFilterKey: AssetPreFilterKey {
        AssetPreFilteringSupport.preFilterKey(
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight,
            mediaSubtypesRaw: mediaSubtypesRaw,
            aspectBucket: aspectBucket,
            megaPixelBucket: megaPixelBucket
        )
    }

    func hasChanges(comparedTo existing: IndexedAssetMO?) -> Bool {
        guard let existing else { return true }

        return existing.creationDate != creationDate
            || existing.pixelWidth != pixelWidth
            || existing.pixelHeight != pixelHeight
            || existing.isFavorite != isFavorite
            || existing.mediaSubtypesRaw != mediaSubtypesRaw
            || existing.aspectBucket != aspectBucket
            || existing.megaPixelBucket != megaPixelBucket
            || existing.captureWindowBucket != captureWindowBucket
    }

    func apply(
        to object: IndexedAssetMO,
        indexedAt: Date,
        scanSessionID: String
    ) {
        object.localIdentifier = localIdentifier
        object.creationDate = creationDate
        object.pixelWidth = pixelWidth
        object.pixelHeight = pixelHeight
        object.isFavorite = isFavorite
        object.mediaSubtypesRaw = mediaSubtypesRaw
        object.aspectBucket = aspectBucket
        object.megaPixelBucket = megaPixelBucket
        object.captureWindowBucket = captureWindowBucket
        object.lastIndexedAt = indexedAt
        object.scanSessionID = scanSessionID
    }
}

/// Snapshot of the indexed asset set at a point in time.
struct AssetIndexingSnapshot: Sendable {
    let localIdentifier: String
    let preFilterKey: AssetPreFilterKey

    init(managedObject: IndexedAssetMO) {
        localIdentifier = managedObject.localIdentifier
        preFilterKey = AssetPreFilteringSupport.preFilterKey(
            pixelWidth: managedObject.pixelWidth,
            pixelHeight: managedObject.pixelHeight,
            mediaSubtypesRaw: managedObject.mediaSubtypesRaw,
            aspectBucket: managedObject.aspectBucket,
            megaPixelBucket: managedObject.megaPixelBucket
        )
    }
}
