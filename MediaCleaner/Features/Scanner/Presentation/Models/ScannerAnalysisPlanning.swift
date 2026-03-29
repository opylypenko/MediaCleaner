//
//  ScannerAnalysisPlanning.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Photos

/// High-level strategies available for the next scan pass.
enum ScannerAnalysisMode: Equatable {
    case full
    case incremental
    case noChanges
}

/// Concrete plan describing what the next analysis pass should process.
struct ScannerAnalysisPlan {
    let mode: ScannerAnalysisMode
    let assetsToAnalyze: [PHAsset]
    let baselineGroups: [DuplicateGroup]
    let candidateCount: Int
}

/// Chooses between full, incremental, and no-op scan paths.
enum ScannerAnalysisPlanner {
    static func makePlan(
        allAssets: [PHAsset],
        existingGroups: [DuplicateGroup],
        indexSummary: AssetIndexingSummary?,
        hasKnownPreviousResult: Bool,
        forceFullAnalysis: Bool,
        incrementalFallbackCoverageThreshold: Double
    ) -> ScannerAnalysisPlan {
        if forceFullAnalysis {
            return ScannerAnalysisPlan(
                mode: .full,
                assetsToAnalyze: allAssets,
                baselineGroups: [],
                candidateCount: allAssets.count
            )
        }

        guard let indexSummary else {
            return ScannerAnalysisPlan(
                mode: .full,
                assetsToAnalyze: allAssets,
                baselineGroups: [],
                candidateCount: allAssets.count
            )
        }

        let assetsByIdentifier = Dictionary(uniqueKeysWithValues: allAssets.map { ($0.localIdentifier, $0) })
        let staleIdentifiers = Set(indexSummary.removedStaleAssetIdentifiers)
        let changedIdentifiers = Set(indexSummary.changedAssetIdentifiers)
        let directlyImpactedIdentifiers = staleIdentifiers.union(changedIdentifiers)

        let existingGroupContext = relatedIdentifiers(
            in: existingGroups,
            touchingAnyOf: directlyImpactedIdentifiers
        )
        let candidateIdentifierSet = Set(indexSummary.recommendedRescanIdentifiers).union(existingGroupContext)
        let candidateCount = candidateIdentifierSet.count

        guard !candidateIdentifierSet.isEmpty else {
            // After app restart we may only have index metadata, not in-memory groups/report,
            // so skipping Vision analysis would hide previously found results.
            guard hasKnownPreviousResult else {
                return ScannerAnalysisPlan(
                    mode: .full,
                    assetsToAnalyze: allAssets,
                    baselineGroups: [],
                    candidateCount: allAssets.count
                )
            }

            let baselineGroups = removingGroups(existingGroups, touchingAnyOf: staleIdentifiers)
            return ScannerAnalysisPlan(
                mode: .noChanges,
                assetsToAnalyze: [],
                baselineGroups: baselineGroups,
                candidateCount: 0
            )
        }

        let candidateAssets = candidateIdentifierSet.compactMap { assetsByIdentifier[$0] }
        let candidateAssetsIdentifierSet = Set(candidateAssets.map(\.localIdentifier))
        let impactedForGroupReplacement = staleIdentifiers.union(candidateAssetsIdentifierSet)
        let baselineGroups = removingGroups(existingGroups, touchingAnyOf: impactedForGroupReplacement)

        guard candidateAssets.count > 1 else {
            return ScannerAnalysisPlan(
                mode: .noChanges,
                assetsToAnalyze: [],
                baselineGroups: baselineGroups,
                candidateCount: candidateCount
            )
        }

        let candidateCoverage = Double(candidateAssets.count) / Double(max(allAssets.count, 1))
        if candidateCoverage >= incrementalFallbackCoverageThreshold {
            return ScannerAnalysisPlan(
                mode: .full,
                assetsToAnalyze: allAssets,
                baselineGroups: [],
                candidateCount: candidateCount
            )
        }

        return ScannerAnalysisPlan(
            mode: .incremental,
            assetsToAnalyze: candidateAssets,
            baselineGroups: baselineGroups,
            candidateCount: candidateCount
        )
    }

    private static func relatedIdentifiers(
        in groups: [DuplicateGroup],
        touchingAnyOf identifiers: Set<String>
    ) -> Set<String> {
        guard !identifiers.isEmpty else { return [] }

        var related: Set<String> = []
        for group in groups where !identifiers.isDisjoint(with: Set(group.localIdentifiers)) {
            related.formUnion(group.localIdentifiers)
        }
        return related
    }

    private static func removingGroups(
        _ groups: [DuplicateGroup],
        touchingAnyOf identifiers: Set<String>
    ) -> [DuplicateGroup] {
        guard !identifiers.isEmpty else { return groups }
        return groups.filter { Set($0.localIdentifiers).isDisjoint(with: identifiers) }
    }
}
