//
//  AssetPreFilteringSupport.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation
import Photos

/// Coarse metadata signature used to bucket candidate photos before Vision work.
struct AssetPreFilterKey: Hashable, Sendable {
    let aspectBucket: Int
    let megaPixelBucket: Int
    let isScreenshot: Bool
    let isPanorama: Bool
    let isDepthEffect: Bool
    let isHDR: Bool
}

/// Builds cheap pre-filtering keys and time buckets for candidate photos.
enum AssetPreFilteringSupport {
    static func preFilterKey(for asset: PHAsset) -> AssetPreFilterKey {
        let width = asset.pixelWidth
        let height = asset.pixelHeight
        let subtypes = asset.mediaSubtypes

        return AssetPreFilterKey(
            aspectBucket: aspectBucket(width: width, height: height),
            megaPixelBucket: megaPixelBucket(width: width, height: height),
            isScreenshot: subtypes.contains(.photoScreenshot),
            isPanorama: subtypes.contains(.photoPanorama),
            isDepthEffect: subtypes.contains(.photoDepthEffect),
            isHDR: subtypes.contains(.photoHDR)
        )
    }

    static func preFilterKey(
        pixelWidth: Int32,
        pixelHeight: Int32,
        mediaSubtypesRaw: Int64,
        aspectBucket: Int16,
        megaPixelBucket: Int16
    ) -> AssetPreFilterKey {
        AssetPreFilterKey(
            aspectBucket: Int(aspectBucket),
            megaPixelBucket: Int(megaPixelBucket),
            isScreenshot: hasSubtype(mediaSubtypesRaw, subtype: .photoScreenshot),
            isPanorama: hasSubtype(mediaSubtypesRaw, subtype: .photoPanorama),
            isDepthEffect: hasSubtype(mediaSubtypesRaw, subtype: .photoDepthEffect),
            isHDR: hasSubtype(mediaSubtypesRaw, subtype: .photoHDR)
        )
    }

    static func aspectBucket(width: Int, height: Int) -> Int {
        let longSide = max(max(width, 1), max(height, 1))
        let shortSide = min(max(width, 1), max(height, 1))
        let ratio = Double(longSide) / Double(shortSide)
        return Int((ratio * 20).rounded())
    }

    static func megaPixelBucket(width: Int, height: Int) -> Int {
        let megaPixels = Double(max(width * height, 1)) / 1_000_000
        return Int((megaPixels / 0.6).rounded())
    }

    static func captureWindowBucket(
        for creationDate: Date?,
        windowMinutes: Int
    ) -> Int? {
        guard let creationDate else { return nil }
        let windowSeconds = max(windowMinutes, 1) * 60
        return Int(creationDate.timeIntervalSince1970) / windowSeconds
    }

    private static func hasSubtype(_ rawValue: Int64, subtype: PHAssetMediaSubtype) -> Bool {
        let valueBits = UInt64(bitPattern: rawValue)
        let subtypeBits = UInt64(subtype.rawValue)
        return (valueBits & subtypeBits) != 0
    }
}
