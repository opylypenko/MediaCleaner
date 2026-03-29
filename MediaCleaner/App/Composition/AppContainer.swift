//
//  AppContainer.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation

/// Holds long-lived app services and feature dependencies.
final class AppContainer {
    let logger: AppLogProvider
    let photoLibraryService: PhotoLibraryServiceProtocol
    let photoThumbnailLoader: PhotoThumbnailLoader
    let duplicateDetector: VisionDuplicateDetecting
    let assetIndexingService: AssetIndexingServiceProtocol
    let scanCacheStore: ScannerCacheStore

    init(
        logger: AppLogProvider,
        photoLibraryService: PhotoLibraryServiceProtocol,
        photoThumbnailLoader: PhotoThumbnailLoader,
        duplicateDetector: VisionDuplicateDetecting,
        assetIndexingService: AssetIndexingServiceProtocol,
        scanCacheStore: ScannerCacheStore
    ) {
        self.logger = logger
        self.photoLibraryService = photoLibraryService
        self.photoThumbnailLoader = photoThumbnailLoader
        self.duplicateDetector = duplicateDetector
        self.assetIndexingService = assetIndexingService
        self.scanCacheStore = scanCacheStore
    }
}
