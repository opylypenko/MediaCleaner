//
//  ScannerMatchStrengthStoreTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Verifies persistence of the user's match-strength preference.
final class ScannerMatchStrengthStoreTests: XCTestCase {
    func testLoadReturnsNilWhenValueIsMissing() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        let store = ScannerMatchStrengthStore(defaults: defaults, key: "scanner.matchStrength.test")

        XCTAssertNil(store.load())
    }

    func testLoadClampsPersistedValue() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        let key = "scanner.matchStrength.test"
        let store = ScannerMatchStrengthStore(defaults: defaults, key: key)

        defaults.set(3.0, forKey: key)
        XCTAssertEqual(store.load(), 1)

        defaults.set(-2.0, forKey: key)
        XCTAssertEqual(store.load(), 0)
    }

    func testSavePersistsValue() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        let key = "scanner.matchStrength.test"
        let store = ScannerMatchStrengthStore(defaults: defaults, key: key)

        store.save(0.42)

        XCTAssertEqual(defaults.double(forKey: key), 0.42, accuracy: 0.0001)
    }
}
