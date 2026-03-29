//
//  AppLogTypes.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Describes supported log severities for app logging.
enum AppLogLevel: Int, CaseIterable, Comparable, Sendable {
    case trace = 0
    case debug = 1
    case info = 2
    case notice = 3
    case warning = 4
    case error = 5
    case fault = 6
    case off = 7

    static func < (lhs: AppLogLevel, rhs: AppLogLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var label: String {
        switch self {
        case .trace: return "TRACE"
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .notice: return "NOTICE"
        case .warning: return "WARNING"
        case .error: return "ERROR"
        case .fault: return "FAULT"
        case .off: return "OFF"
        }
    }
}

/// Selects where log messages should be written.
struct AppLogDestination: OptionSet, Sendable {
    let rawValue: Int

    static let unified = AppLogDestination(rawValue: 1 << 0)
    static let console = AppLogDestination(rawValue: 1 << 1)
}

/// Groups logs by feature or subsystem.
enum AppLogCategory: String, CaseIterable, Sendable {
    case app
    case ui
    case scan
    case cache
}

typealias AppLogEmitter = @Sendable (
    _ level: AppLogLevel,
    _ category: AppLogCategory,
    _ message: String,
    _ file: StaticString,
    _ line: UInt
) -> Void
