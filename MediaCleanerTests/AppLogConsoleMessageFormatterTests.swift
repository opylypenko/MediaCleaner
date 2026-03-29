//
//  AppLogConsoleMessageFormatterTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Verifies console log formatting stays readable and stable.
final class AppLogConsoleMessageFormatterTests: XCTestCase {
    func testFormatIncludesTimestampLevelCategoryMessageAndLocation() {
        let message = AppLogConsoleMessageFormatter.format(
            level: .warning,
            category: .scan,
            message: "Potential duplicate group mismatch",
            file: "ScannerViewModel.swift",
            line: 42,
            date: Date(timeIntervalSince1970: 0)
        )

        XCTAssertEqual(
            message,
            "[1970-01-01T00:00:00.000Z] [WARNING] [scan] Potential duplicate group mismatch (ScannerViewModel.swift:42)"
        )
    }
}
