//
//  ScannerGroupPresentationBuilderTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Verifies duplicate groups are filtered and ordered for UI presentation.
final class ScannerGroupPresentationBuilderTests: XCTestCase {
    func testGroupsMatchingThresholdFiltersByBestDistance() {
        let builder = makeBuilder(threshold: 0.15)
        let near = makeGroup(id: "near", distance: 0.1, identifiers: ["a", "b"])
        let far = makeGroup(id: "far", distance: 0.2, identifiers: ["c", "d"])

        let filtered = builder.groupsMatchingThreshold([near, far])

        XCTAssertEqual(filtered.map(\.id), ["near"])
    }

    func testInScanPreviewGroupsKeepsOnlyCoverIdentifier() {
        let builder = makeBuilder()
        let group = DuplicateGroup(
            id: "preview",
            localIdentifiers: ["a", "b", "c"],
            totalCount: 3,
            averageDistance: 0.1,
            pairDistances: [],
            mostRecentCreationDate: Date(),
            mostRecentIdentifier: "b",
            recommendedKeepIdentifier: "a"
        )

        let preview = builder.inScanPreviewGroups(from: [group])

        XCTAssertEqual(preview.count, 1)
        XCTAssertEqual(preview.first?.localIdentifiers, ["b"])
        XCTAssertEqual(preview.first?.count, 3)
    }

    func testCompactFinalGroupsRespectsLimits() {
        let builder = ScannerGroupPresentationBuilder(
            threshold: 0.2,
            sortOrder: .newest,
            inScanPreviewGroupsLimit: 10,
            finalGroupsLimit: 1,
            finalGroupIdentifiersLimit: 2
        )
        let first = makeGroup(id: "first", distance: 0.1, identifiers: ["a", "b", "c"])
        let second = makeGroup(id: "second", distance: 0.1, identifiers: ["d", "e", "f"])

        let compacted = builder.compactFinalGroups([first, second])

        XCTAssertEqual(compacted.count, 1)
        XCTAssertEqual(compacted.first?.localIdentifiers, ["a", "b"])
        XCTAssertEqual(compacted.first?.count, 3)
    }

    private func makeBuilder(threshold: Float = 0.2) -> ScannerGroupPresentationBuilder {
        ScannerGroupPresentationBuilder(
            threshold: threshold,
            sortOrder: .newest,
            inScanPreviewGroupsLimit: 10,
            finalGroupsLimit: 10,
            finalGroupIdentifiersLimit: 10
        )
    }

    private func makeGroup(
        id: String,
        distance: Float,
        identifiers: [String]
    ) -> DuplicateGroup {
        DuplicateGroup(
            id: id,
            localIdentifiers: identifiers,
            averageDistance: distance,
            mostRecentCreationDate: Date(),
            mostRecentIdentifier: identifiers.first,
            recommendedKeepIdentifier: identifiers.first
        )
    }
}
