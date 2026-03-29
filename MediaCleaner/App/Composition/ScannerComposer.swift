//
//  ScannerComposer.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import SwiftUI

/// Composes scanner feature views and view models from app dependencies.
enum ScannerComposer {
    @MainActor
    static func makeScannerView(container: AppContainer) -> ScannerView {
        let viewModel = ScannerViewModel(
            photoLibraryService: container.photoLibraryService,
            photoThumbnailLoader: container.photoThumbnailLoader,
            duplicateDetector: container.duplicateDetector,
            assetIndexingService: container.assetIndexingService,
            scanCacheStore: container.scanCacheStore,
            logger: container.logger.scan,
            configuration: .default,
            defaults: .standard
        )
        return ScannerView(
            viewModel: viewModel,
            logger: container.logger.ui
        )
    }
}
