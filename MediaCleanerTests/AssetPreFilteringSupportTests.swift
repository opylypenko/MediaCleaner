//
//  AssetPreFilteringSupportTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Photos
import XCTest
@testable import MediaCleaner

/// Validates pre-filtering keys and time bucket behavior.
final class AssetPreFilteringSupportTests: XCTestCase {
    func testAspectBucketUsesLongSideRatio() {
        XCTAssertEqual(AssetPreFilteringSupport.aspectBucket(width: 400, height: 200), 40)
        XCTAssertEqual(AssetPreFilteringSupport.aspectBucket(width: 200, height: 400), 40)
        XCTAssertEqual(AssetPreFilteringSupport.aspectBucket(width: 300, height: 300), 20)
    }

    func testMegaPixelBucketUsesSharedGranularity() {
        XCTAssertEqual(AssetPreFilteringSupport.megaPixelBucket(width: 1_200, height: 1_000), 2)
        XCTAssertEqual(AssetPreFilteringSupport.megaPixelBucket(width: 4_032, height: 3_024), 20)
    }

    func testPreFilterKeyDecodesSubtypeFlagsFromRawValue() {
        let rawValue = Int64(
            PHAssetMediaSubtype.photoScreenshot.rawValue
                | PHAssetMediaSubtype.photoHDR.rawValue
        )
        let key = AssetPreFilteringSupport.preFilterKey(
            pixelWidth: 200,
            pixelHeight: 100,
            mediaSubtypesRaw: rawValue,
            aspectBucket: 40,
            megaPixelBucket: 1
        )

        XCTAssertEqual(key.aspectBucket, 40)
        XCTAssertEqual(key.megaPixelBucket, 1)
        XCTAssertTrue(key.isScreenshot)
        XCTAssertFalse(key.isPanorama)
        XCTAssertFalse(key.isDepthEffect)
        XCTAssertTrue(key.isHDR)
    }

    func testCaptureWindowBucketUsesRequestedWindowMinutes() {
        let date = Date(timeIntervalSince1970: 3_700)

        XCTAssertEqual(
            AssetPreFilteringSupport.captureWindowBucket(for: date, windowMinutes: 30),
            2
        )
        XCTAssertEqual(
            AssetPreFilteringSupport.captureWindowBucket(for: date, windowMinutes: 5),
            12
        )
        XCTAssertNil(AssetPreFilteringSupport.captureWindowBucket(for: nil, windowMinutes: 30))
    }
}
