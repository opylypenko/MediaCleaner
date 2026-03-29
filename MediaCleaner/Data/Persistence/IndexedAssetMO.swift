//
//  IndexedAssetMO.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import CoreData

@objc(IndexedAssetMO)
/// Core Data entity backing stored asset indexing metadata.
final class IndexedAssetMO: NSManagedObject {
    @NSManaged var localIdentifier: String
    @NSManaged var creationDate: Date?
    @NSManaged var pixelWidth: Int32
    @NSManaged var pixelHeight: Int32
    @NSManaged var isFavorite: Bool
    @NSManaged var mediaSubtypesRaw: Int64
    @NSManaged var aspectBucket: Int16
    @NSManaged var megaPixelBucket: Int16
    @NSManaged var captureWindowBucket: Int64
    @NSManaged var lastIndexedAt: Date
    @NSManaged var scanSessionID: String

    @nonobjc
    class func fetchRequest() -> NSFetchRequest<IndexedAssetMO> {
        NSFetchRequest<IndexedAssetMO>(entityName: "IndexedAsset")
    }
}
