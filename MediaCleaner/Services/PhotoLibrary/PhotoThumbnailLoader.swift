//
//  PhotoThumbnailLoader.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Photos
import UIKit

@MainActor
/// Loads and caches small `UIImage` thumbnails for photo assets.
final class PhotoThumbnailLoader {
    private let imageManager = PHCachingImageManager()
    private let cache = NSCache<NSString, UIImage>()

    init() {
        cache.countLimit = 700
        cache.totalCostLimit = 120 * 1_024 * 1_024
    }

    func thumbnail(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        let key = cacheKey(for: localIdentifier, targetSize: targetSize)

        if let cached = cache.object(forKey: key as NSString) {
            return cached
        }

        guard let asset = fetchAsset(for: localIdentifier) else {
            return nil
        }

        let image = await requestImage(for: asset, targetSize: targetSize)
        if let image {
            let cost = Int(targetSize.width * targetSize.height * 4)
            cache.setObject(image, forKey: key as NSString, cost: max(cost, 1))
        }

        return image
    }

    func clearCache() {
        cache.removeAllObjects()
    }

    private func fetchAsset(for localIdentifier: String) -> PHAsset? {
        let result = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        return result.firstObject
    }

    private func requestImage(for asset: PHAsset, targetSize: CGSize) async -> UIImage? {
        let options = PHImageRequestOptions()
        // `.highQualityFormat` avoids degraded-only callback sequences that can leave
        // the continuation unresolved in low-memory/photo-cloud edge cases.
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false

        return await withCheckedContinuation { continuation in
            var didResume = false
            var degradedFallbackImage: UIImage?

            imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: options
            ) { image, info in
                if didResume { return }

                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if isDegraded {
                    degradedFallbackImage = image
                    return
                }

                let isCancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                let hasError = info?[PHImageErrorKey] != nil
                didResume = true

                if isCancelled || hasError {
                    continuation.resume(returning: degradedFallbackImage)
                } else {
                    continuation.resume(returning: image ?? degradedFallbackImage)
                }
            }
        }
    }

    private func cacheKey(for localIdentifier: String, targetSize: CGSize) -> String {
        let width = Int(targetSize.width.rounded())
        let height = Int(targetSize.height.rounded())
        return "\(localIdentifier)-\(width)x\(height)"
    }
}
