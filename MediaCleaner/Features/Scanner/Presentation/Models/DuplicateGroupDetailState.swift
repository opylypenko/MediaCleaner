//
//  DuplicateGroupDetailState.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Local UI state and selection rules for the duplicate detail screen.
struct DuplicateGroupDetailState {
    var selectedIndex = 0
    var feedbackMessage: String?
    private(set) var identifiers: [String]
    private(set) var keepIdentifiers: Set<String>

    init(group: DuplicateGroup) {
        identifiers = group.localIdentifiers

        let initialKeepIdentifier =
            group.recommendedKeepIdentifier
            .flatMap { group.localIdentifiers.contains($0) ? $0 : nil }
            ?? group.localIdentifiers.first
        if let initialKeepIdentifier {
            keepIdentifiers = [initialKeepIdentifier]
        } else {
            keepIdentifiers = []
        }
    }

    var nonKeptIdentifiers: [String] {
        identifiers.filter { !isKept($0) }
    }

    var removableCount: Int {
        nonKeptIdentifiers.count
    }

    var keptCount: Int {
        keepIdentifiers.count
    }

    var currentIdentifier: String? {
        guard identifiers.indices.contains(selectedIndex) else { return nil }
        return identifiers[selectedIndex]
    }

    var shouldShowEmptyState: Bool {
        identifiers.isEmpty
    }

    var currentPositionLabel: String {
        guard !identifiers.isEmpty else { return "0 / 0" }
        return "\(selectedIndex + 1) / \(identifiers.count)"
    }

    var canUnkeepCurrent: Bool {
        guard let currentIdentifier else { return false }
        guard isKept(currentIdentifier) else { return true }
        return keptCount > 1
    }

    func isKept(_ localIdentifier: String) -> Bool {
        keepIdentifiers.contains(localIdentifier)
    }

    mutating func toggleKeep(for localIdentifier: String) {
        guard identifiers.contains(localIdentifier) else { return }

        if keepIdentifiers.contains(localIdentifier) {
            guard keepIdentifiers.count > 1 else {
                feedbackMessage = "Keep at least one photo in this group."
                return
            }
            keepIdentifiers.remove(localIdentifier)
            feedbackMessage = nil
        } else {
            keepIdentifiers.insert(localIdentifier)
            feedbackMessage = nil
        }
    }

    mutating func applyDeletion(of identifiersToDelete: [String]) -> Bool {
        let deleteSet = Set(identifiersToDelete)
        identifiers.removeAll { deleteSet.contains($0) }
        syncKeepIdentifiers()
        return identifiers.count <= 1
    }

    mutating func setFeedbackMessage(_ message: String?) {
        feedbackMessage = message
    }

    mutating func setSelectedIndex(_ index: Int) {
        guard identifiers.indices.contains(index) else { return }
        selectedIndex = index
    }

    private mutating func syncKeepIdentifiers() {
        guard !identifiers.isEmpty else {
            keepIdentifiers.removeAll()
            selectedIndex = 0
            return
        }

        let updatedSet = Set(identifiers)
        keepIdentifiers = keepIdentifiers.intersection(updatedSet)
        if keepIdentifiers.isEmpty, let fallback = identifiers.first {
            keepIdentifiers.insert(fallback)
        }

        selectedIndex = min(selectedIndex, identifiers.count - 1)
    }
}

/// Toolbar-facing projection of the detail screen state.
struct DuplicateGroupDetailToolbarState {
    let showsActions: Bool
    let keepButtonTitle: String
    let canToggleKeep: Bool
    let canDelete: Bool
    let deleteButtonTitle: String
    let confirmationButtonTitle: String

    init(detailState: DuplicateGroupDetailState, isDeleting: Bool) {
        let hasIdentifiers = !detailState.identifiers.isEmpty
        let currentIdentifier = detailState.currentIdentifier
        let isCurrentKept = currentIdentifier.map(detailState.isKept) ?? false

        showsActions = currentIdentifier != nil
        keepButtonTitle = isCurrentKept ? "Unkeep" : "Keep"
        canToggleKeep = !isDeleting && hasIdentifiers && detailState.canUnkeepCurrent
        canDelete = !isDeleting && detailState.removableCount > 0 && hasIdentifiers
        deleteButtonTitle = "Delete \(detailState.removableCount)"
        confirmationButtonTitle = "Delete \(detailState.removableCount) Photos"
    }
}
