//
//  ScannerCacheSessionTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

@MainActor
/// Covers in-memory cache session behavior for the scanner feature.
final class ScannerCacheSessionTests: XCTestCase {
    func testPersistLoadAndClearUpdateSnapshotState() async throws {
        let persistenceController = PersistenceController(inMemory: true)
        let store = ScannerCacheStore(
            persistenceController: persistenceController,
            logger: AppLogProvider.disabled.cache,
            cacheKey: "scanner-cache-session-test"
        )
        let group = DuplicateGroup(
            id: "a|b",
            localIdentifiers: ["a", "b"],
            averageDistance: 0.1,
            mostRecentCreationDate: Date(),
            mostRecentIdentifier: "a",
            recommendedKeepIdentifier: "a"
        )

        let savingSession = ScannerCacheSession(store: store)
        await savingSession.persist(groups: [group], threshold: 0.22)
        let savingThreshold = try XCTUnwrap(savingSession.lastKnownThreshold)

        XCTAssertTrue(savingSession.hasCachedSnapshot)
        XCTAssertEqual(savingThreshold, Float(0.22), accuracy: 0.0001)

        let loadingSession = ScannerCacheSession(store: store)
        let snapshot = await loadingSession.loadSnapshotIfNeeded()
        let loadingThreshold = try XCTUnwrap(loadingSession.lastKnownThreshold)

        XCTAssertTrue(loadingSession.hasLoadedSnapshot)
        XCTAssertTrue(loadingSession.hasCachedSnapshot)
        XCTAssertEqual(loadingThreshold, Float(0.22), accuracy: 0.0001)
        XCTAssertEqual(snapshot?.duplicateGroups.count, 1)

        await loadingSession.clear()

        XCTAssertFalse(loadingSession.hasCachedSnapshot)
        XCTAssertNil(loadingSession.lastKnownThreshold)
    }
}
