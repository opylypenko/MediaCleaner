//
//  AppContainerFactory.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation

/// Builds the live dependency container for the application.
enum AppContainerFactory {
    static func make(
        logger: AppLogProvider,
        photoLibraryService: PhotoLibraryServiceProtocol,
        photoThumbnailLoader: PhotoThumbnailLoader,
        duplicateDetector: VisionDuplicateDetecting,
        assetIndexingService: AssetIndexingServiceProtocol,
        scanCacheStore: ScannerCacheStore
    ) -> AppContainer {
        return AppContainer(
            logger: logger,
            photoLibraryService: photoLibraryService,
            photoThumbnailLoader: photoThumbnailLoader,
            duplicateDetector: duplicateDetector,
            assetIndexingService: assetIndexingService,
            scanCacheStore: scanCacheStore
        )
    }

    @MainActor
    static func makeLive() -> AppContainer {
        let logger: AppLogProvider = .live
        let persistenceController = PersistenceController()
        let photoLibraryService = PhotoLibraryService()
        let photoThumbnailLoader = PhotoThumbnailLoader()
        let duplicateDetector = VisionDuplicateDetector()
        let assetIndexingService = AssetIndexingService(persistenceController: persistenceController)
        let scanCacheStore = ScannerCacheStore(
            persistenceController: persistenceController,
            logger: logger.cache
        )

        return make(
            logger: logger,
            photoLibraryService: photoLibraryService,
            photoThumbnailLoader: photoThumbnailLoader,
            duplicateDetector: duplicateDetector,
            assetIndexingService: assetIndexingService,
            scanCacheStore: scanCacheStore
        )
    }
}
