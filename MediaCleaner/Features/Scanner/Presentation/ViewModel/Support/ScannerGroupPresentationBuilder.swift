//
//  ScannerGroupPresentationBuilder.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Builds sorted, filtered duplicate groups for scanner presentation.
struct ScannerGroupPresentationBuilder {
    let threshold: Float
    let sortOrder: DuplicateGroupSortOrder
    let inScanPreviewGroupsLimit: Int
    let finalGroupsLimit: Int
    let finalGroupIdentifiersLimit: Int

    func sortedGroupsForDisplay(_ groups: [DuplicateGroup]) -> [DuplicateGroup] {
        DuplicateGroupSorting.sorted(groups, by: sortOrder)
    }

    func groupsMatchingThreshold(_ groups: [DuplicateGroup]) -> [DuplicateGroup] {
        groups.filter { $0.bestDistance <= threshold }
    }

    func inScanPreviewGroups(from groups: [DuplicateGroup]) -> [DuplicateGroup] {
        guard !groups.isEmpty else { return [] }
        return groups
            .prefix(inScanPreviewGroupsLimit)
            .map(makePreviewGroup)
    }

    func compactFinalGroups(_ groups: [DuplicateGroup]) -> [DuplicateGroup] {
        guard !groups.isEmpty else { return [] }
        return groups
            .prefix(finalGroupsLimit)
            .map { compactIdentifiers(in: $0, limit: finalGroupIdentifiersLimit) }
    }

    private func makePreviewGroup(_ group: DuplicateGroup) -> DuplicateGroup {
        let cover = group.mostRecentIdentifier ?? group.recommendedKeepIdentifier ?? group.localIdentifiers.first
        return DuplicateGroup(
            id: group.id,
            localIdentifiers: cover.map { [$0] } ?? [],
            totalCount: group.count,
            averageDistance: group.averageDistance,
            pairDistances: [],
            mostRecentCreationDate: group.mostRecentCreationDate,
            mostRecentIdentifier: group.mostRecentIdentifier,
            recommendedKeepIdentifier: group.recommendedKeepIdentifier
        )
    }

    private func compactIdentifiers(in group: DuplicateGroup, limit: Int) -> DuplicateGroup {
        guard limit > 0, group.localIdentifiers.count > limit else { return group }
        let trimmedIdentifiers = Array(group.localIdentifiers.prefix(limit))
        return DuplicateGroup(
            id: group.id,
            localIdentifiers: trimmedIdentifiers,
            totalCount: group.count,
            averageDistance: group.averageDistance,
            pairDistances: group.pairDistances,
            mostRecentCreationDate: group.mostRecentCreationDate,
            mostRecentIdentifier: group.mostRecentIdentifier,
            recommendedKeepIdentifier: group.recommendedKeepIdentifier
        )
    }
}
