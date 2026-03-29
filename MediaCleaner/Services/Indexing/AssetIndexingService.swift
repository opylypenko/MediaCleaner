//
//  AssetIndexingService.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import CoreData
import Photos

/// Actor that syncs photo metadata into persistence and reports diffs.
actor AssetIndexingService: AssetIndexingServiceProtocol {
    private struct UpsertResult {
        var changedIdentifiers: Set<String>
        var changedSignatures: Set<AssetPreFilterKey>
    }

    private struct StaleDeletionResult {
        let count: Int
        let identifiers: Set<String>
    }

    private let persistenceController: PersistenceController

    init(persistenceController: PersistenceController) {
        self.persistenceController = persistenceController
    }

    func rebuildIndex(
        with assets: [PHAsset],
        scanSessionID: String,
        batchSize: Int,
        progress: (@MainActor @Sendable (AssetIndexingProgress) -> Void)?
    ) async throws -> AssetIndexingSummary {
        let startedAt = Date()
        let effectiveBatchSize = max(batchSize, 1)

        guard !assets.isEmpty else {
            return AssetIndexingSummary(
                totalInputAssets: 0,
                indexedAssets: 0,
                changedAssetCount: 0,
                changedAssetIdentifiers: [],
                removedStaleAssets: 0,
                removedStaleAssetIdentifiers: [],
                totalIndexedAssetsAfterSync: 0,
                recommendedRescanIdentifiers: [],
                batchCount: 0,
                elapsedMilliseconds: 0
            )
        }

        let chunks = assets.chunked(size: effectiveBatchSize)
        var indexedCount = 0
        var changedIdentifiers: Set<String> = []
        var changedSignatures: Set<AssetPreFilterKey> = []

        for chunk in chunks {
            let upsertResult = try await upsert(chunk, scanSessionID: scanSessionID)
            changedIdentifiers.formUnion(upsertResult.changedIdentifiers)
            changedSignatures.formUnion(upsertResult.changedSignatures)
            indexedCount += chunk.count
            await progress?(
                AssetIndexingProgress(indexedCount: indexedCount, totalCount: assets.count)
            )
        }

        let staleDeletion = try await deleteStaleAssets(except: scanSessionID)
        let recommendedRescanIdentifiers = try await recommendedRescanIdentifiers(
            for: changedSignatures,
            alwaysInclude: changedIdentifiers
        )
        let totalIndexedAssetsAfterSync = try await totalIndexedAssetsCount()
        let elapsedMilliseconds = Int((Date().timeIntervalSince(startedAt) * 1_000).rounded())

        return AssetIndexingSummary(
            totalInputAssets: assets.count,
            indexedAssets: indexedCount,
            changedAssetCount: changedIdentifiers.count,
            changedAssetIdentifiers: changedIdentifiers.sorted(),
            removedStaleAssets: staleDeletion.count,
            removedStaleAssetIdentifiers: staleDeletion.identifiers.sorted(),
            totalIndexedAssetsAfterSync: totalIndexedAssetsAfterSync,
            recommendedRescanIdentifiers: recommendedRescanIdentifiers.sorted(),
            batchCount: chunks.count,
            elapsedMilliseconds: elapsedMilliseconds
        )
    }

    func removeFromIndex(localIdentifiers: [String]) async throws -> Int {
        let uniqueIdentifiers = Array(Set(localIdentifiers))
        guard !uniqueIdentifiers.isEmpty else { return 0 }

        let viewContext = persistenceController.container.viewContext
        return try await persistenceController.performBackgroundTask { context in
            let request = NSFetchRequest<NSFetchRequestResult>(entityName: "IndexedAsset")
            request.predicate = NSPredicate(format: "localIdentifier IN %@", uniqueIdentifiers)

            let matchedCount = try context.count(for: request)
            guard matchedCount > 0 else { return 0 }

            let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
            deleteRequest.resultType = .resultTypeObjectIDs
            let result = try context.execute(deleteRequest) as? NSBatchDeleteResult

            if let objectIDs = result?.result as? [NSManagedObjectID], !objectIDs.isEmpty {
                NSManagedObjectContext.mergeChanges(
                    fromRemoteContextSave: [NSDeletedObjectsKey: objectIDs],
                    into: [viewContext]
                )
            }

            return matchedCount
        }
    }

    private func upsert(_ assets: [PHAsset], scanSessionID: String) async throws -> UpsertResult {
        guard !assets.isEmpty else {
            return UpsertResult(changedIdentifiers: [], changedSignatures: [])
        }

        return try await persistenceController.performBackgroundTask { context in
            let identifiers = assets.map(\.localIdentifier)
            let request = IndexedAssetMO.fetchRequest()
            request.predicate = NSPredicate(format: "localIdentifier IN %@", identifiers)
            let existing = try context.fetch(request)

            var existingByIdentifier: [String: IndexedAssetMO] = [:]
            existingByIdentifier.reserveCapacity(existing.count)
            for item in existing {
                existingByIdentifier[item.localIdentifier] = item
            }

            let indexedAt = Date()
            var changedIdentifiers: Set<String> = []
            var changedSignatures: Set<AssetPreFilterKey> = []
            changedIdentifiers.reserveCapacity(assets.count)
            changedSignatures.reserveCapacity(assets.count)

            for asset in assets {
                let metadata = AssetIndexingMetadata(asset: asset)
                let object = existingByIdentifier[metadata.localIdentifier] ?? IndexedAssetMO(context: context)
                let didChange = metadata.hasChanges(comparedTo: existingByIdentifier[metadata.localIdentifier])

                if didChange {
                    changedIdentifiers.insert(metadata.localIdentifier)
                    changedSignatures.insert(metadata.preFilterKey)
                }

                metadata.apply(to: object, indexedAt: indexedAt, scanSessionID: scanSessionID)
            }

            if context.hasChanges {
                try context.save()
            }

            return UpsertResult(
                changedIdentifiers: changedIdentifiers,
                changedSignatures: changedSignatures
            )
        }
    }

    private func deleteStaleAssets(except scanSessionID: String) async throws -> StaleDeletionResult {
        let viewContext = persistenceController.container.viewContext
        return try await persistenceController.performBackgroundTask { context in
            let staleIdentifiersRequest = NSFetchRequest<NSDictionary>(entityName: "IndexedAsset")
            staleIdentifiersRequest.predicate = NSPredicate(format: "scanSessionID != %@", scanSessionID)
            staleIdentifiersRequest.resultType = .dictionaryResultType
            staleIdentifiersRequest.propertiesToFetch = ["localIdentifier"]

            let staleRows = try context.fetch(staleIdentifiersRequest)
            let staleIdentifiers = Set(staleRows.compactMap { $0["localIdentifier"] as? String })
            let staleCount = staleIdentifiers.count
            guard staleCount > 0 else {
                return StaleDeletionResult(count: 0, identifiers: [])
            }

            let staleDeleteRequest = NSFetchRequest<NSFetchRequestResult>(entityName: "IndexedAsset")
            staleDeleteRequest.predicate = NSPredicate(format: "scanSessionID != %@", scanSessionID)

            let deleteRequest = NSBatchDeleteRequest(fetchRequest: staleDeleteRequest)
            deleteRequest.resultType = .resultTypeObjectIDs
            let result = try context.execute(deleteRequest) as? NSBatchDeleteResult

            if let objectIDs = result?.result as? [NSManagedObjectID], !objectIDs.isEmpty {
                NSManagedObjectContext.mergeChanges(
                    fromRemoteContextSave: [NSDeletedObjectsKey: objectIDs],
                    into: [viewContext]
                )
            }

            return StaleDeletionResult(count: staleCount, identifiers: staleIdentifiers)
        }
    }

    private func totalIndexedAssetsCount() async throws -> Int {
        try await persistenceController.performBackgroundTask { context in
            let request = NSFetchRequest<NSFetchRequestResult>(entityName: "IndexedAsset")
            return try context.count(for: request)
        }
    }

    private func recommendedRescanIdentifiers(
        for changedSignatures: Set<AssetPreFilterKey>,
        alwaysInclude changedIdentifiers: Set<String>
    ) async throws -> Set<String> {
        guard !changedSignatures.isEmpty else { return changedIdentifiers }

        let aspectBuckets = Set(changedSignatures.map(\.aspectBucket))
        let megaPixelBuckets = Set(changedSignatures.map(\.megaPixelBucket))

        let snapshots: [AssetIndexingSnapshot] = try await persistenceController.performBackgroundTask { context in
            let request = IndexedAssetMO.fetchRequest()
            request.predicate = NSPredicate(
                format: "aspectBucket IN %@ AND megaPixelBucket IN %@",
                Array(aspectBuckets),
                Array(megaPixelBuckets)
            )

            return try context.fetch(request).map(AssetIndexingSnapshot.init(managedObject:))
        }

        var identifiers = changedIdentifiers
        identifiers.reserveCapacity(changedIdentifiers.count + snapshots.count)

        for snapshot in snapshots {
            if changedSignatures.contains(snapshot.preFilterKey) {
                identifiers.insert(snapshot.localIdentifier)
            }
        }

        return identifiers
    }
}
