//
//  PersistenceController+BackgroundTasks.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import CoreData

extension PersistenceController {
    func performBackgroundTask<T>(
        _ operation: @escaping (NSManagedObjectContext) throws -> T
    ) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            container.performBackgroundTask { context in
                do {
                    context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
                    let result = try operation(context)
                    continuation.resume(returning: result)
                } catch {
                    context.rollback()
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
