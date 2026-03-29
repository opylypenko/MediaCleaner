//
//  PersistenceManagedObjectModelTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import CoreData
import XCTest
@testable import MediaCleaner

/// Ensures the hand-built Core Data model matches expected entities.
final class PersistenceManagedObjectModelTests: XCTestCase {
    func testManagedObjectModelContainsExpectedEntities() {
        let model = PersistenceController.managedObjectModel()
        let entityNames = Set(model.entities.compactMap(\.name))

        XCTAssertEqual(entityNames, ["IndexedAsset", "ScanCacheEntry"])
    }

    func testIndexedAssetEntityHasExpectedConstraintAndIndex() throws {
        let entity = try XCTUnwrap(
            PersistenceController.managedObjectModel().entitiesByName["IndexedAsset"]
        )
        let index = try XCTUnwrap(entity.indexes.first)
        let element = try XCTUnwrap(index.elements.first)
        let property = try XCTUnwrap(element.property)

        XCTAssertEqual(entity.uniquenessConstraints.count, 1)
        XCTAssertEqual(entity.uniquenessConstraints.first as? [String], ["localIdentifier"])
        XCTAssertEqual(index.name, "indexedAsset_localIdentifier_idx")
        XCTAssertEqual(property.name, "localIdentifier")
    }

    func testScanCacheEntityHasExpectedConstraintAndIndex() throws {
        let entity = try XCTUnwrap(
            PersistenceController.managedObjectModel().entitiesByName["ScanCacheEntry"]
        )
        let index = try XCTUnwrap(entity.indexes.first)
        let element = try XCTUnwrap(index.elements.first)
        let property = try XCTUnwrap(element.property)

        XCTAssertEqual(entity.uniquenessConstraints.count, 1)
        XCTAssertEqual(entity.uniquenessConstraints.first as? [String], ["cacheKey"])
        XCTAssertEqual(index.name, "scanCache_cacheKey_idx")
        XCTAssertEqual(property.name, "cacheKey")
    }
}
