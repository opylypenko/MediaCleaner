//
//  ArrayChunkingTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Covers shared array chunking helpers used by scanner processing.
final class ArrayChunkingTests: XCTestCase {
    func testChunkedReturnsEmptyArrayForEmptyInput() {
        let values: [Int] = []

        XCTAssertEqual(values.chunked(size: 3), [])
    }

    func testChunkedReturnsSingleChunkWhenSizeIsNotPositive() {
        let values = [1, 2, 3]

        XCTAssertEqual(values.chunked(size: 0), [[1, 2, 3]])
        XCTAssertEqual(values.chunked(size: -4), [[1, 2, 3]])
    }

    func testChunkedSplitsArrayIntoExpectedBatches() {
        let values = Array(1...7)

        XCTAssertEqual(values.chunked(size: 3), [[1, 2, 3], [4, 5, 6], [7]])
    }
}
