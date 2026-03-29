//
//  AppLogConsoleMessageFormatter.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Formats log records into readable console strings.
enum AppLogConsoleMessageFormatter {
    static func format(
        level: AppLogLevel,
        category: AppLogCategory,
        message: String,
        file: StaticString,
        line: UInt,
        date: Date = Date()
    ) -> String {
        let timestamp = makeTimestampFormatter().string(from: date)
        return "[\(timestamp)] [\(level.label)] [\(category.rawValue)] \(message) (\(file):\(line))"
    }

    private static func makeTimestampFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }
}
