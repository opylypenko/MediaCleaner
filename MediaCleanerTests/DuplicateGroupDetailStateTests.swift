//
//  DuplicateGroupDetailStateTests.swift
//  MediaCleanerTests
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import XCTest
@testable import MediaCleaner

/// Covers local state transitions for the duplicate detail screen.
final class DuplicateGroupDetailStateTests: XCTestCase {
    func testInitUsesRecommendedKeepIdentifierWhenAvailable() {
        let state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "b"))

        XCTAssertTrue(state.isKept("b"))
        XCTAssertEqual(state.keptCount, 1)
        XCTAssertEqual(state.removableCount, 2)
    }

    func testInitFallsBackToFirstIdentifierWhenRecommendedKeepIsMissing() {
        let state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "missing"))

        XCTAssertTrue(state.isKept("a"))
        XCTAssertFalse(state.isKept("missing"))
        XCTAssertEqual(state.keptCount, 1)
        XCTAssertEqual(state.removableCount, 2)
    }

    func testToggleKeepPreventsRemovingLastKeptPhoto() {
        var state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "a"))

        state.toggleKeep(for: "a")

        XCTAssertTrue(state.isKept("a"))
        XCTAssertEqual(state.feedbackMessage, "Keep at least one photo in this group.")
    }

    func testToggleKeepAddsAndRemovesAdditionalKeptPhoto() {
        var state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "a"))

        state.toggleKeep(for: "b")
        XCTAssertTrue(state.isKept("b"))
        XCTAssertEqual(state.keptCount, 2)

        state.toggleKeep(for: "b")
        XCTAssertFalse(state.isKept("b"))
        XCTAssertEqual(state.keptCount, 1)
    }

    func testApplyDeletionKeepsSelectionConsistentAndReturnsDismissFlag() {
        var state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "a"))
        state.setSelectedIndex(2)

        let shouldDismiss = state.applyDeletion(of: ["b"])

        XCTAssertFalse(shouldDismiss)
        XCTAssertEqual(state.identifiers, ["a", "c"])
        XCTAssertEqual(state.selectedIndex, 1)
        XCTAssertEqual(state.currentIdentifier, "c")
    }

    func testApplyDeletionRequestsDismissWhenOnePhotoRemains() {
        var state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "a"))

        let shouldDismiss = state.applyDeletion(of: ["b", "c"])

        XCTAssertTrue(shouldDismiss)
        XCTAssertEqual(state.identifiers, ["a"])
    }

    func testCurrentPositionLabelUsesZeroStateForEmptyGroup() {
        let state = DuplicateGroupDetailState(
            group: DuplicateGroup(
                id: "empty",
                localIdentifiers: [],
                averageDistance: 0.1,
                mostRecentCreationDate: nil,
                mostRecentIdentifier: nil,
                recommendedKeepIdentifier: nil
            )
        )

        XCTAssertEqual(state.currentPositionLabel, "0 / 0")
    }

    func testToolbarStateUsesKeepTitleForNonKeptCurrentPhoto() {
        var state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "a"))
        state.setSelectedIndex(1)

        let toolbarState = DuplicateGroupDetailToolbarState(
            detailState: state,
            isDeleting: false
        )

        XCTAssertTrue(toolbarState.showsActions)
        XCTAssertEqual(toolbarState.keepButtonTitle, "Keep")
        XCTAssertTrue(toolbarState.canToggleKeep)
    }

    func testToolbarStateDisablesDeletionWhileDeleteIsRunning() {
        let state = DuplicateGroupDetailState(group: makeGroup(recommendedKeepIdentifier: "a"))

        let toolbarState = DuplicateGroupDetailToolbarState(
            detailState: state,
            isDeleting: true
        )

        XCTAssertFalse(toolbarState.canToggleKeep)
        XCTAssertFalse(toolbarState.canDelete)
        XCTAssertEqual(toolbarState.deleteButtonTitle, "Delete 2")
    }

    private func makeGroup(recommendedKeepIdentifier: String?) -> DuplicateGroup {
        DuplicateGroup(
            id: "a|b|c",
            localIdentifiers: ["a", "b", "c"],
            averageDistance: 0.1,
            mostRecentCreationDate: Date(),
            mostRecentIdentifier: "a",
            recommendedKeepIdentifier: recommendedKeepIdentifier
        )
    }
}
