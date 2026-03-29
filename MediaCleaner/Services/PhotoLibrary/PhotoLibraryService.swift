//
//  PhotoLibraryService.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Photos

@MainActor
/// Main-actor wrapper around PhotoKit authorization, fetch, and delete APIs.
final class PhotoLibraryService: PhotoLibraryServiceProtocol {
    private static let simulatesDeletionInDebugBuild: Bool = {
        #if DEBUG
        true
        #else
        false
        #endif
    }()

    func currentAuthorizationState() -> PhotoLibraryAuthorizationState {
        photoLibraryAuthorizationState(
            for: PHPhotoLibrary.authorizationStatus(for: .readWrite)
        )
    }

    func requestAuthorization() async -> PhotoLibraryAuthorizationState {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: photoLibraryAuthorizationState(for: status))
            }
        }
    }

    func fetchAllImageAssets() async -> [PHAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [
            NSSortDescriptor(key: "creationDate", ascending: false)
        ]
        return collectAssets(from: PHAsset.fetchAssets(with: .image, options: options))
    }

    func fetchAssets(localIdentifiers: [String]) async -> [PHAsset] {
        let uniqueIdentifiers = uniqueIdentifiersPreservingOrder(localIdentifiers)
        guard !uniqueIdentifiers.isEmpty else { return [] }

        let fetched = collectAssets(
            from: PHAsset.fetchAssets(withLocalIdentifiers: uniqueIdentifiers, options: nil)
        )

        guard fetched.count > 1 else { return fetched }

        let byIdentifier = Dictionary(uniqueKeysWithValues: fetched.map { ($0.localIdentifier, $0) })
        return uniqueIdentifiers.compactMap { byIdentifier[$0] }
    }

    func deleteAssets(localIdentifiers: [String]) async throws -> PhotoDeletionResult {
        let uniqueIdentifiers = uniqueIdentifiersPreservingOrder(localIdentifiers)
        guard !uniqueIdentifiers.isEmpty else {
            return PhotoDeletionResult(
                requestedCount: 0,
                affectedCount: 0,
                mode: .executed
            )
        }

        if Self.simulatesDeletionInDebugBuild {
            return PhotoDeletionResult(
                requestedCount: uniqueIdentifiers.count,
                affectedCount: uniqueIdentifiers.count,
                mode: .debugSimulation
            )
        }

        let assets = PHAsset.fetchAssets(withLocalIdentifiers: uniqueIdentifiers, options: nil)
        let affectedCount = assets.count

        guard affectedCount > 0 else {
            return PhotoDeletionResult(
                requestedCount: uniqueIdentifiers.count,
                affectedCount: 0,
                mode: .executed
            )
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.deleteAssets(assets)
            }, completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                if success {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: NSError(
                        domain: "PhotoLibraryService",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Unknown deletion failure."]
                    ))
                }
            })
        }

        return PhotoDeletionResult(
            requestedCount: uniqueIdentifiers.count,
            affectedCount: affectedCount,
            mode: .executed
        )
    }
    private func collectAssets(from result: PHFetchResult<PHAsset>) -> [PHAsset] {
        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)

        result.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }

        return assets
    }

    private func uniqueIdentifiersPreservingOrder(_ identifiers: [String]) -> [String] {
        var seen: Set<String> = []
        var unique: [String] = []
        unique.reserveCapacity(identifiers.count)

        for identifier in identifiers where seen.insert(identifier).inserted {
            unique.append(identifier)
        }

        return unique
    }
}

private func photoLibraryAuthorizationState(
    for status: PHAuthorizationStatus
) -> PhotoLibraryAuthorizationState {
    switch status {
    case .authorized:
        return .authorized
    case .limited:
        return .limited
    case .denied:
        return .denied
    case .restricted:
        return .restricted
    case .notDetermined:
        return .notDetermined
    @unknown default:
        return .denied
    }
}
