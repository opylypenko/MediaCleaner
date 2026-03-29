//
//  AppLogger.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation
import OSLog

/// Writes formatted log records to the configured destinations.
enum AppLogger {
    private struct Configuration: Sendable {
        var minLevel: AppLogLevel
        var destinations: AppLogDestination
    }

    private static let subsystem = "MediaCleaner"
    private static let channelsByCategory: [AppLogCategory: Logger] = {
        var values: [AppLogCategory: Logger] = [:]
        values.reserveCapacity(AppLogCategory.allCases.count)
        for category in AppLogCategory.allCases {
            values[category] = Logger(subsystem: subsystem, category: category.rawValue)
        }
        return values
    }()

    static func emit(
        level: AppLogLevel,
        category: AppLogCategory,
        message: String,
        file: StaticString,
        line: UInt
    ) {
        let config = defaultConfiguration
        guard shouldLog(level, with: config) else { return }

        if config.destinations.contains(.unified) {
            emitToUnified(level: level, category: category, message: message)
        }

        if config.destinations.contains(.console) {
            emitToConsole(level: level, category: category, message: message, file: file, line: line)
        }
    }

    private static func shouldLog(_ level: AppLogLevel, with config: Configuration) -> Bool {
        guard !config.destinations.isEmpty else { return false }
        guard config.minLevel != .off else { return false }
        return level.rawValue >= config.minLevel.rawValue
    }

    private static func emitToUnified(
        level: AppLogLevel,
        category: AppLogCategory,
        message: String
    ) {
        guard let logger = channelsByCategory[category] else { return }

        switch level {
        case .trace:
            logger.debug("\(message, privacy: .public)")
        case .debug:
            logger.debug("\(message, privacy: .public)")
        case .info:
            logger.info("\(message, privacy: .public)")
        case .notice:
            logger.notice("\(message, privacy: .public)")
        case .warning:
            logger.notice("\(message, privacy: .public)")
        case .error:
            logger.error("\(message, privacy: .public)")
        case .fault:
            logger.fault("\(message, privacy: .public)")
        case .off:
            break
        }
    }

    private static func emitToConsole(
        level: AppLogLevel,
        category: AppLogCategory,
        message: String,
        file: StaticString,
        line: UInt
    ) {
        print(
            AppLogConsoleMessageFormatter.format(
                level: level,
                category: category,
                message: message,
                file: file,
                line: line
            )
        )
    }

    private static var defaultConfiguration: Configuration {
        #if DEBUG
        Configuration(minLevel: .debug, destinations: [.unified])
        #else
        Configuration(minLevel: .notice, destinations: [.unified])
        #endif
    }
}
