//
//  ScannerCacheSession.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

@MainActor
/// Keeps the in-memory view of cached scan state in sync with persistence.
final class ScannerCacheSession {
    private let store: ScannerCacheStore

    private(set) var hasLoadedSnapshot = false
    private(set) var hasCachedSnapshot = false
    private(set) var lastKnownThreshold: Float?

    init(store: ScannerCacheStore) {
        self.store = store
    }

    func loadSnapshotIfNeeded() async -> ScannerCacheSnapshot? {
        guard !hasLoadedSnapshot else { return nil }
        hasLoadedSnapshot = true

        guard let snapshot = await store.load() else { return nil }
        hasCachedSnapshot = true
        lastKnownThreshold = snapshot.threshold
        return snapshot
    }

    func persist(groups: [DuplicateGroup], threshold: Float) async {
        await store.save(groups: groups, threshold: threshold)
        hasCachedSnapshot = true
        lastKnownThreshold = threshold
    }

    func clear() async {
        await store.clear()
        hasCachedSnapshot = false
        lastKnownThreshold = nil
    }
}
