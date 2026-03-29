//
//  AppLogChannel.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation
import Darwin

/// Lightweight logger configured for a single category and destination set.
struct AppLogChannel: Sendable {
    private let category: AppLogCategory
    private let emitter: AppLogEmitter

    init(category: AppLogCategory, emitter: @escaping AppLogEmitter) {
        self.category = category
        self.emitter = emitter
    }

    func trace(_ message: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        emitter(.trace, category, message(), file, line)
    }

    func debug(_ message: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        emitter(.debug, category, message(), file, line)
    }

    func info(_ message: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        emitter(.info, category, message(), file, line)
    }

    func notice(_ message: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        emitter(.notice, category, message(), file, line)
    }

    func warning(_ message: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        emitter(.warning, category, message(), file, line)
    }

    func error(_ message: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        emitter(.error, category, message(), file, line)
    }

    func fault(_ message: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        emitter(.fault, category, message(), file, line)
    }

    func debugMemory(_ context: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        debug(AppMemoryFootprint.message(for: context()), file: file, line: line)
    }

    func noticeMemory(_ context: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        notice(AppMemoryFootprint.message(for: context()), file: file, line: line)
    }

    func errorMemory(_ context: @autoclosure () -> String, file: StaticString = #fileID, line: UInt = #line) {
        error(AppMemoryFootprint.message(for: context()), file: file, line: line)
    }
}

/// Captures a lightweight snapshot of current process memory usage for debugging.
private enum AppMemoryFootprint {
    static func message(for context: String) -> String {
        guard let snapshot = current() else {
            return "\(context). memory=unavailable"
        }

        return "\(context). memory footprint=\(snapshot.footprintMB)MB resident=\(snapshot.residentMB)MB"
    }

    private static func current() -> (footprintMB: Int, residentMB: Int)? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size
        )

        let result: kern_return_t = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPointer in
                task_info(
                    mach_task_self_,
                    task_flavor_t(TASK_VM_INFO),
                    intPointer,
                    &count
                )
            }
        }

        guard result == KERN_SUCCESS else { return nil }

        let bytesPerMegabyte = 1_048_576.0
        let footprintMB = Int((Double(info.phys_footprint) / bytesPerMegabyte).rounded())
        let residentMB = Int((Double(info.resident_size) / bytesPerMegabyte).rounded())
        return (footprintMB, residentMB)
    }
}

/// Describes a provider that can vend category-specific log channels.
protocol AppLogProviding: Sendable {
    var app: AppLogChannel { get }
    var ui: AppLogChannel { get }
    var scan: AppLogChannel { get }
    var cache: AppLogChannel { get }
}

/// Default log channel provider used across the app.
struct AppLogProvider: AppLogProviding, Sendable {
    let app: AppLogChannel
    let ui: AppLogChannel
    let scan: AppLogChannel
    let cache: AppLogChannel

    init(emitter: @escaping AppLogEmitter) {
        app = AppLogChannel(category: .app, emitter: emitter)
        ui = AppLogChannel(category: .ui, emitter: emitter)
        scan = AppLogChannel(category: .scan, emitter: emitter)
        cache = AppLogChannel(category: .cache, emitter: emitter)
    }

    private static let liveEmitter: AppLogEmitter = { level, category, message, file, line in
        AppLogger.emit(level: level, category: category, message: message, file: file, line: line)
    }

    static let live = AppLogProvider(emitter: liveEmitter)
    static let disabled = AppLogProvider(emitter: { _, _, _, _, _ in })
}
