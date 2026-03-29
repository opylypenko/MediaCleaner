//
//  ScannerCacheStore.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import CoreData
import Foundation

/// Persists and restores scanner results between launches.
actor ScannerCacheStore {
    private let persistenceController: PersistenceController
    private let cacheKey: String
    private let logger: AppLogChannel
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private let entityName = "ScanCacheEntry"
    private let keyField = "cacheKey"
    private let payloadField = "payloadData"
    private let savedAtField = "savedAt"
    private let maxPayloadBytes = 12 * 1024 * 1024

    init(
        persistenceController: PersistenceController,
        logger: AppLogChannel,
        cacheKey: String = "default"
    ) {
        self.persistenceController = persistenceController
        self.logger = logger
        self.cacheKey = cacheKey
    }

    func load() async -> ScannerCacheSnapshot? {
        do {
            let payloadData: Data? = try await persistenceController.performBackgroundTask { context in
                let request = NSFetchRequest<NSDictionary>(entityName: self.entityName)
                request.predicate = NSPredicate(format: "%K == %@", self.keyField, self.cacheKey)
                request.fetchLimit = 1
                request.resultType = .dictionaryResultType
                request.propertiesToFetch = [self.payloadField]

                guard let row = try context.fetch(request).first else { return nil }
                return row[self.payloadField] as? Data
            }

            guard let payloadData else { return nil }
            guard payloadData.count <= maxPayloadBytes else {
                logger.error("Cached scanner payload is oversized and will be discarded.")
                await clear()
                return nil
            }

            do {
                return try decoder.decode(ScannerCacheSnapshot.self, from: payloadData)
            } catch {
                logger.error("Failed to decode cached scanner payload: \(error.localizedDescription)")
                await clear()
                return nil
            }
        } catch {
            logger.error("Failed to load cached scanner payload: \(error.localizedDescription)")
            return nil
        }
    }

    func save(groups: [DuplicateGroup], threshold: Float) async {
        let payload = ScannerCacheSnapshot(groups: groups, threshold: threshold)
        guard let data = try? encoder.encode(payload) else {
            logger.error("Failed to encode scanner cache payload.")
            return
        }

        do {
            try await persistenceController.performBackgroundTask { context in
                let request = NSFetchRequest<NSManagedObject>(entityName: self.entityName)
                request.predicate = NSPredicate(format: "%K == %@", self.keyField, self.cacheKey)
                request.fetchLimit = 1

                let object = try context.fetch(request).first
                    ?? NSEntityDescription.insertNewObject(forEntityName: self.entityName, into: context)

                object.setValue(self.cacheKey, forKey: self.keyField)
                object.setValue(data, forKey: self.payloadField)
                object.setValue(Date(), forKey: self.savedAtField)

                if context.hasChanges {
                    try context.save()
                }
            }
        } catch {
            logger.error("Failed to save scanner cache payload: \(error.localizedDescription)")
            return
        }
    }

    func clear() async {
        do {
            try await persistenceController.performBackgroundTask { context in
                let request = NSFetchRequest<NSFetchRequestResult>(entityName: self.entityName)
                request.predicate = NSPredicate(format: "%K == %@", self.keyField, self.cacheKey)

                let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
                _ = try context.execute(deleteRequest)
            }
        } catch {
            logger.error("Failed to clear scanner cache payload: \(error.localizedDescription)")
            return
        }
    }

}

/// Serializable snapshot of cached scanner state.
struct ScannerCacheSnapshot: Codable, Sendable {
    let threshold: Float
    let savedAt: Date
    let groups: [ScannerCachedGroup]

    init(groups: [DuplicateGroup], threshold: Float, savedAt: Date = Date()) {
        self.threshold = threshold
        self.savedAt = savedAt
        self.groups = groups.map(ScannerCachedGroup.init)
    }

    var duplicateGroups: [DuplicateGroup] {
        groups.map(\.duplicateGroup)
    }
}

/// Codable representation of a duplicate group stored in cache.
struct ScannerCachedGroup: Codable, Sendable {
    private static let storedIdentifiersLimit = 60

    let id: String
    let localIdentifiers: [String]
    let totalCount: Int
    let averageDistance: Float
    let mostRecentCreationDate: Date?
    let mostRecentIdentifier: String?
    let recommendedKeepIdentifier: String?

    init(group: DuplicateGroup) {
        id = group.id
        if group.localIdentifiers.count > Self.storedIdentifiersLimit {
            localIdentifiers = Array(group.localIdentifiers.prefix(Self.storedIdentifiersLimit))
        } else {
            localIdentifiers = group.localIdentifiers
        }
        totalCount = group.count
        averageDistance = group.averageDistance
        mostRecentCreationDate = group.mostRecentCreationDate
        mostRecentIdentifier = group.mostRecentIdentifier
        recommendedKeepIdentifier = group.recommendedKeepIdentifier
    }

    var duplicateGroup: DuplicateGroup {
        DuplicateGroup(
            id: id,
            localIdentifiers: localIdentifiers,
            totalCount: totalCount,
            averageDistance: averageDistance,
            pairDistances: [],
            mostRecentCreationDate: mostRecentCreationDate,
            mostRecentIdentifier: mostRecentIdentifier,
            recommendedKeepIdentifier: recommendedKeepIdentifier
        )
    }

    enum CodingKeys: String, CodingKey {
        case id
        case localIdentifiers
        case totalCount
        case averageDistance
        case mostRecentCreationDate
        case mostRecentIdentifier
        case recommendedKeepIdentifier
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        localIdentifiers = try container.decode([String].self, forKey: .localIdentifiers)
        totalCount = try container.decodeIfPresent(Int.self, forKey: .totalCount) ?? localIdentifiers.count
        averageDistance = try container.decode(Float.self, forKey: .averageDistance)
        mostRecentCreationDate = try container.decodeIfPresent(Date.self, forKey: .mostRecentCreationDate)
        mostRecentIdentifier = try container.decodeIfPresent(String.self, forKey: .mostRecentIdentifier)
        recommendedKeepIdentifier = try container.decodeIfPresent(String.self, forKey: .recommendedKeepIdentifier)
    }
}
