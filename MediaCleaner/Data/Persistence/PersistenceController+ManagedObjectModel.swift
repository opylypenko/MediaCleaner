//
//  PersistenceController+ManagedObjectModel.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import CoreData

extension PersistenceController {
    private static let indexedAssetEntityName = "IndexedAsset"
    private static let scanCacheEntityName = "ScanCacheEntry"

    static func managedObjectModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()
        model.entities = [
            makeIndexedAssetEntity(),
            makeScanCacheEntity()
        ]
        return model
    }

    private static func makeIndexedAssetEntity() -> NSEntityDescription {
        let localIdentifier = makeAttribute(
            name: "localIdentifier",
            type: .stringAttributeType,
            defaultValue: ""
        )
        let creationDate = makeAttribute(
            name: "creationDate",
            type: .dateAttributeType,
            isOptional: true
        )
        let pixelWidth = makeAttribute(
            name: "pixelWidth",
            type: .integer32AttributeType,
            defaultValue: 0
        )
        let pixelHeight = makeAttribute(
            name: "pixelHeight",
            type: .integer32AttributeType,
            defaultValue: 0
        )
        let isFavorite = makeAttribute(
            name: "isFavorite",
            type: .booleanAttributeType,
            defaultValue: false
        )
        let mediaSubtypesRaw = makeAttribute(
            name: "mediaSubtypesRaw",
            type: .integer64AttributeType,
            defaultValue: 0
        )
        let aspectBucket = makeAttribute(
            name: "aspectBucket",
            type: .integer16AttributeType,
            defaultValue: 0
        )
        let megaPixelBucket = makeAttribute(
            name: "megaPixelBucket",
            type: .integer16AttributeType,
            defaultValue: 0
        )
        let captureWindowBucket = makeAttribute(
            name: "captureWindowBucket",
            type: .integer64AttributeType,
            defaultValue: 0
        )
        let lastIndexedAt = makeAttribute(
            name: "lastIndexedAt",
            type: .dateAttributeType,
            defaultValue: Date.distantPast
        )
        let scanSessionID = makeAttribute(
            name: "scanSessionID",
            type: .stringAttributeType,
            defaultValue: ""
        )

        let entity = NSEntityDescription()
        entity.name = indexedAssetEntityName
        entity.managedObjectClassName = NSStringFromClass(IndexedAssetMO.self)
        entity.properties = [
            localIdentifier,
            creationDate,
            pixelWidth,
            pixelHeight,
            isFavorite,
            mediaSubtypesRaw,
            aspectBucket,
            megaPixelBucket,
            captureWindowBucket,
            lastIndexedAt,
            scanSessionID
        ]
        entity.indexes = [
            makeIndex(name: "indexedAsset_localIdentifier_idx", property: localIdentifier)
        ]
        entity.uniquenessConstraints = [["localIdentifier"]]
        return entity
    }

    private static func makeScanCacheEntity() -> NSEntityDescription {
        let cacheKey = makeAttribute(
            name: "cacheKey",
            type: .stringAttributeType,
            defaultValue: ""
        )
        let payloadData = makeAttribute(
            name: "payloadData",
            type: .binaryDataAttributeType,
            defaultValue: Data()
        )
        let savedAt = makeAttribute(
            name: "savedAt",
            type: .dateAttributeType,
            defaultValue: Date.distantPast
        )

        let entity = NSEntityDescription()
        entity.name = scanCacheEntityName
        entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        entity.properties = [cacheKey, payloadData, savedAt]
        entity.indexes = [
            makeIndex(name: "scanCache_cacheKey_idx", property: cacheKey)
        ]
        entity.uniquenessConstraints = [["cacheKey"]]
        return entity
    }

    private static func makeAttribute(
        name: String,
        type: NSAttributeType,
        isOptional: Bool = false,
        defaultValue: Any? = nil
    ) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = isOptional
        attribute.defaultValue = defaultValue
        return attribute
    }

    private static func makeIndex(
        name: String,
        property: NSPropertyDescription
    ) -> NSFetchIndexDescription {
        let element = NSFetchIndexElementDescription(
            property: property,
            collationType: .binary
        )
        return NSFetchIndexDescription(name: name, elements: [element])
    }
}
