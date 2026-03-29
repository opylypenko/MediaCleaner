//
//  DuplicateGroupSortingTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation
import XCTest
@testable import MediaCleaner

/// Verifies the shared duplicate-group sorting policies.
final class DuplicateGroupSortingTests: XCTestCase {
    func testNewestSortPrefersRecentGroups() {
        let groups = [
            makeGroup(id: "old", count: 2, averageDistance: 0.06, dateOffset: -300),
            makeGroup(id: "new", count: 2, averageDistance: 0.08, dateOffset: 0),
        ]

        let sorted = DuplicateGroupSorting.sorted(groups, by: .newest)

        XCTAssertEqual(sorted.map(\.id), ["new", "old"])
    }

    func testLargestSortPrefersHigherCountBeforeDate() {
        let groups = [
            makeGroup(id: "smaller", count: 2, averageDistance: 0.03, dateOffset: 0),
            makeGroup(id: "larger", count: 4, averageDistance: 0.10, dateOffset: -300),
        ]

        let sorted = DuplicateGroupSorting.sorted(groups, by: .largest)

        XCTAssertEqual(sorted.map(\.id), ["larger", "smaller"])
    }

    func testBestMatchSortPrefersLowerDistanceBeforeDate() {
        let groups = [
            makeGroup(id: "weaker", count: 3, averageDistance: 0.18, dateOffset: 0),
            makeGroup(id: "stronger", count: 2, averageDistance: 0.05, dateOffset: -600),
        ]

        let sorted = DuplicateGroupSorting.sorted(groups, by: .bestMatch)

        XCTAssertEqual(sorted.map(\.id), ["stronger", "weaker"])
    }

    private func makeGroup(
        id: String,
        count: Int,
        averageDistance: Float,
        dateOffset: TimeInterval
    ) -> DuplicateGroup {
        let identifiers = (0..<count).map { "\(id)-\($0)" }
        return DuplicateGroup(
            id: id,
            localIdentifiers: identifiers,
            averageDistance: averageDistance,
            pairDistances: [averageDistance],
            mostRecentCreationDate: Date().addingTimeInterval(dateOffset),
            mostRecentIdentifier: identifiers.first,
            recommendedKeepIdentifier: identifiers.first
        )
    }
}
