//
//  ScannerMatchStrengthStore.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Persists the user's chosen scan sensitivity in user defaults.
struct ScannerMatchStrengthStore {
    private let defaults: UserDefaults
    private let key: String

    init(
        defaults: UserDefaults = .standard,
        key: String = "scanner.matchStrength"
    ) {
        self.defaults = defaults
        self.key = key
    }

    func load() -> Double? {
        guard defaults.object(forKey: key) != nil else { return nil }
        let value = defaults.double(forKey: key)
        return min(max(value, 0), 1)
    }

    func save(_ value: Double) {
        defaults.set(value, forKey: key)
    }
}
