//
//  PairMathTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Verifies pair-count math used for planning and progress.
final class PairMathTests: XCTestCase {
    func testPairCountReturnsZeroForCountsLessThanTwo() {
        XCTAssertEqual(PairMath.pairCount(for: -5), 0)
        XCTAssertEqual(PairMath.pairCount(for: 0), 0)
        XCTAssertEqual(PairMath.pairCount(for: 1), 0)
    }

    func testPairCountMatchesCombinatoricsFormula() {
        XCTAssertEqual(PairMath.pairCount(for: 2), 1)
        XCTAssertEqual(PairMath.pairCount(for: 3), 3)
        XCTAssertEqual(PairMath.pairCount(for: 10), 45)
        XCTAssertEqual(PairMath.pairCount(for: 120), 7140)
    }

    func testPairCountPerformance() {
        measure {
            var checksum: UInt64 = 0

            for index in 1...50_000 {
                let count = index % 1_500
                checksum &+= UInt64(PairMath.pairCount(for: count))
            }

            XCTAssertNotEqual(checksum, 0)
        }
    }
}
