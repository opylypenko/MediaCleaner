//
//  AppLogChannelTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Verifies channel-level logging behavior and category routing.
final class AppLogChannelTests: XCTestCase {
    func testProviderRoutesLevelCategoryAndLocationToEmitter() {
        let captured = CapturedEvent()

        let provider = AppLogProvider(emitter: { level, category, message, file, line in
            captured.level = level
            captured.category = category
            captured.message = message
            captured.file = String(describing: file)
            captured.line = line
        })

        provider.scan.warning("Potential duplicate mismatch", file: "VisionDuplicateDetector.swift", line: 128)

        XCTAssertEqual(captured.level, .warning)
        XCTAssertEqual(captured.category, .scan)
        XCTAssertEqual(captured.message, "Potential duplicate mismatch")
        XCTAssertEqual(captured.file, "VisionDuplicateDetector.swift")
        XCTAssertEqual(captured.line, 128)
    }
}

/// Captures emitted log events for assertions in tests.
private final class CapturedEvent: @unchecked Sendable {
    var level: AppLogLevel?
    var category: AppLogCategory?
    var message: String?
    var file: String?
    var line: UInt?
}
