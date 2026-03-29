//
//  VisionSimilarityProcessing.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation
import Photos
import Vision

/// Feature-print entry paired with the original asset summary.
struct VisionFeaturePrintEntry: @unchecked Sendable {
    let localIdentifier: String
    let observation: VNFeaturePrintObservation
    let creationDate: Date?
}

/// One match produced by comparing two Vision feature prints.
struct VisionComparisonMatch: Sendable {
    let lhsIndex: Int
    let rhsIndex: Int
    let distance: Float
}

/// Batched comparison output used by the detector pipeline.
struct VisionComparisonChunkResult: Sendable {
    let checkedPairCount: Int
    let comparedPairCount: Int
    let closestPairs: [VisionPairMatch]
    let matches: [VisionComparisonMatch]
}

/// Union-find helper used to merge matching assets into duplicate groups.
struct VisionComponentUnionFind {
    private(set) var parent: [Int]
    private(set) var rank: [Int]
    private(set) var edgeSum: [Float]
    private(set) var edgeCount: [Int]

    init(count: Int) {
        parent = Array(0..<count)
        rank = Array(repeating: 0, count: count)
        edgeSum = Array(repeating: 0, count: count)
        edgeCount = Array(repeating: 0, count: count)
    }

    mutating func union(_ lhs: Int, _ rhs: Int, distance: Float) {
        var leftRoot = find(lhs)
        var rightRoot = find(rhs)

        if leftRoot == rightRoot {
            edgeSum[leftRoot] += distance
            edgeCount[leftRoot] += 1
            return
        }

        if rank[leftRoot] < rank[rightRoot] {
            swap(&leftRoot, &rightRoot)
        }

        parent[rightRoot] = leftRoot
        edgeSum[leftRoot] += edgeSum[rightRoot] + distance
        edgeCount[leftRoot] += edgeCount[rightRoot] + 1

        if rank[leftRoot] == rank[rightRoot] {
            rank[leftRoot] += 1
        }
    }

    func root(of index: Int) -> Int {
        var current = index
        while parent[current] != current {
            current = parent[current]
        }
        return current
    }

    func averageDistance(for index: Int) -> Float {
        let componentRoot = root(of: index)
        let edges = edgeCount[componentRoot]
        guard edges > 0 else { return 0 }
        return edgeSum[componentRoot] / Float(edges)
    }

    private mutating func find(_ index: Int) -> Int {
        if parent[index] == index {
            return index
        }

        parent[index] = find(parent[index])
        return parent[index]
    }
}

/// Compares feature-print entries and produces similarity matches.
enum VisionPairComparison {
    static func comparisonRanges(total: Int, workerCount: Int) -> [Range<Int>] {
        guard total > 0 else { return [] }
        let effectiveWorkers = max(1, min(workerCount, total))
        let targetChunks = max(effectiveWorkers * 4, 1)
        let chunkSize = max(Int(ceil(Double(total) / Double(targetChunks))), 1)

        var ranges: [Range<Int>] = []
        ranges.reserveCapacity((total + chunkSize - 1) / chunkSize)

        var start = 0
        while start < total {
            let end = min(start + chunkSize, total)
            ranges.append(start..<end)
            start = end
        }

        return ranges
    }

    static func comparePairs(
        in range: Range<Int>,
        extracted: [VisionFeaturePrintEntry],
        similarityThreshold: Float,
        closestPairsLimit: Int
    ) -> VisionComparisonChunkResult {
        guard !range.isEmpty, extracted.count > 1 else {
            return VisionComparisonChunkResult(
                checkedPairCount: 0,
                comparedPairCount: 0,
                closestPairs: [],
                matches: []
            )
        }

        var checkedPairCount = 0
        var comparedPairCount = 0
        var closestPairs: [VisionPairMatch] = []
        var matches: [VisionComparisonMatch] = []
        matches.reserveCapacity(range.count)

        for i in range {
            let lhs = extracted[i]
            for j in (i + 1)..<extracted.count {
                let rhs = extracted[j]
                checkedPairCount += 1

                if let distance = VisionFeaturePrintExtractor.distance(
                    between: lhs.observation,
                    and: rhs.observation
                ) {
                    comparedPairCount += 1
                    maybeAppendClosestPair(
                        VisionPairMatch(
                            leftIdentifier: lhs.localIdentifier,
                            rightIdentifier: rhs.localIdentifier,
                            distance: distance
                        ),
                        to: &closestPairs,
                        limit: closestPairsLimit
                    )

                    if distance <= similarityThreshold {
                        matches.append(
                            VisionComparisonMatch(
                                lhsIndex: i,
                                rhsIndex: j,
                                distance: distance
                            )
                        )
                    }
                }
            }
        }

        return VisionComparisonChunkResult(
            checkedPairCount: checkedPairCount,
            comparedPairCount: comparedPairCount,
            closestPairs: closestPairs,
            matches: matches
        )
    }

    static func maybeAppendClosestPair(
        _ pair: VisionPairMatch,
        to storage: inout [VisionPairMatch],
        limit: Int
    ) {
        guard limit > 0 else { return }

        if storage.count < limit {
            storage.append(pair)
            return
        }

        var worstIndex = 0
        var worstDistance = storage[0].distance

        for index in storage.indices where storage[index].distance > worstDistance {
            worstDistance = storage[index].distance
            worstIndex = index
        }

        if pair.distance < worstDistance {
            storage[worstIndex] = pair
        }
    }
}

/// Builds final duplicate groups from pairwise similarity matches.
enum VisionDuplicateGrouping {
    static func groups(
        featurePrints: [VisionFeaturePrintEntry],
        components: VisionComponentUnionFind
    ) -> [DuplicateGroup] {
        guard featurePrints.count > 1 else { return [] }

        var membersByRoot: [Int: [Int]] = [:]
        membersByRoot.reserveCapacity(featurePrints.count)
        for index in featurePrints.indices {
            let root = components.root(of: index)
            membersByRoot[root, default: []].append(index)
        }

        var groups: [DuplicateGroup] = []
        groups.reserveCapacity(membersByRoot.count)

        for component in membersByRoot.values where component.count > 1 {
            let ids = component
                .map { featurePrints[$0].localIdentifier }
                .sorted()

            let newestEntry = component
                .map { featurePrints[$0] }
                .max { lhs, rhs in
                    let lhsDate = lhs.creationDate ?? .distantPast
                    let rhsDate = rhs.creationDate ?? .distantPast
                    return lhsDate < rhsDate
                }
            let mostRecentCreationDate = newestEntry?.creationDate
            let mostRecentIdentifier = newestEntry?.localIdentifier
            let fallbackKeepIdentifier = mostRecentIdentifier ?? ids.first

            let pairDistances = pairDistances(in: component, featurePrints: featurePrints)
            let averageDistance = pairDistances.isEmpty
                ? components.averageDistance(for: component[0])
                : (pairDistances.reduce(0, +) / Float(pairDistances.count))

            groups.append(
                DuplicateGroup(
                    id: ids.joined(separator: "|"),
                    localIdentifiers: ids,
                    averageDistance: averageDistance,
                    pairDistances: pairDistances,
                    mostRecentCreationDate: mostRecentCreationDate,
                    mostRecentIdentifier: mostRecentIdentifier,
                    recommendedKeepIdentifier: fallbackKeepIdentifier
                )
            )
        }

        return groups
    }

    static func sortedGroups(_ groups: [DuplicateGroup]) -> [DuplicateGroup] {
        DuplicateGroupSorting.sorted(groups, by: .newest)
    }

    private static func pairDistances(
        in component: [Int],
        featurePrints: [VisionFeaturePrintEntry]
    ) -> [Float] {
        guard component.count > 1 else { return [] }
        var values: [Float] = []
        values.reserveCapacity((component.count * (component.count - 1)) / 2)

        for i in 0..<(component.count - 1) {
            let lhs = featurePrints[component[i]].observation
            for j in (i + 1)..<component.count {
                let rhs = featurePrints[component[j]].observation
                if let distance = VisionFeaturePrintExtractor.distance(between: lhs, and: rhs) {
                    values.append(distance)
                }
            }
        }

        values.sort()
        return values
    }
}

/// Timing and output of post-group quality scoring used for keep recommendations.
struct VisionGroupQualityResult: Sendable {
    let groups: [DuplicateGroup]
    let elapsedSeconds: Double
    let requestImageSeconds: Double
    let scoringSeconds: Double

    static let empty = VisionGroupQualityResult(
        groups: [],
        elapsedSeconds: 0,
        requestImageSeconds: 0,
        scoringSeconds: 0
    )
}

/// Applies keep recommendations after duplicate groups are already known.
enum VisionGroupQualityScoring {
    private struct IndexedQualityAttempt: Sendable {
        let index: Int
        let identifier: String
        let score: Float?
        let timings: VisionAssetQualityAssessmentTimings
    }

    static func applyKeepRecommendations(
        to groups: [DuplicateGroup],
        assetsByIdentifier: [String: PHAsset],
        workerCount: Int,
        qualityAnalysisDimension: Int
    ) async -> VisionGroupQualityResult {
        guard !groups.isEmpty else { return .empty }

        let startedAt = Date()
        let identifiers = uniqueIdentifiers(in: groups)
        let qualityCandidates = identifiers.compactMap { identifier in
            assetsByIdentifier[identifier].map { (identifier, $0) }
        }

        guard !qualityCandidates.isEmpty else {
            return VisionGroupQualityResult(
                groups: groups,
                elapsedSeconds: 0,
                requestImageSeconds: 0,
                scoringSeconds: 0
            )
        }

        let safeWorkerCount = max(1, min(workerCount, qualityCandidates.count))
        var attemptsByIndex = Array<IndexedQualityAttempt?>(repeating: nil, count: qualityCandidates.count)
        var requestImageSeconds: Double = 0
        var scoringSeconds: Double = 0

        await withTaskGroup(of: IndexedQualityAttempt.self) { group in
            var nextIndexToSchedule = 0

            func scheduleNextAttempt() {
                guard nextIndexToSchedule < qualityCandidates.count else { return }
                let index = nextIndexToSchedule
                let (identifier, asset) = qualityCandidates[index]
                nextIndexToSchedule += 1

                group.addTask {
                    let attempt = await VisionFeaturePrintExtractor.scoreQuality(
                        for: asset,
                        qualityAnalysisDimension: qualityAnalysisDimension
                    )

                    return IndexedQualityAttempt(
                        index: index,
                        identifier: identifier,
                        score: attempt.assessment?.score,
                        timings: attempt.timings
                    )
                }
            }

            for _ in 0..<safeWorkerCount {
                scheduleNextAttempt()
            }

            while let attempt = await group.next() {
                attemptsByIndex[attempt.index] = attempt
                requestImageSeconds += attempt.timings.requestImageSeconds
                scoringSeconds += attempt.timings.scoringSeconds
                scheduleNextAttempt()
            }
        }

        let scoresByIdentifier: [String: Float] = Dictionary(
            uniqueKeysWithValues: attemptsByIndex.compactMap { attempt in
                guard let attempt, let score = attempt.score else { return nil }
                return (attempt.identifier, score)
            }
        )

        let scoredGroups = groups.map { group in
            let recommendedKeepIdentifier = keepIdentifier(
                for: group,
                scoresByIdentifier: scoresByIdentifier
            )

            return DuplicateGroup(
                id: group.id,
                localIdentifiers: group.localIdentifiers,
                totalCount: group.totalCount,
                averageDistance: group.averageDistance,
                pairDistances: group.pairDistances,
                mostRecentCreationDate: group.mostRecentCreationDate,
                mostRecentIdentifier: group.mostRecentIdentifier,
                recommendedKeepIdentifier: recommendedKeepIdentifier
            )
        }

        return VisionGroupQualityResult(
            groups: scoredGroups,
            elapsedSeconds: Date().timeIntervalSince(startedAt),
            requestImageSeconds: requestImageSeconds,
            scoringSeconds: scoringSeconds
        )
    }

    private static func uniqueIdentifiers(in groups: [DuplicateGroup]) -> [String] {
        var seen: Set<String> = []
        var identifiers: [String] = []

        for group in groups {
            for identifier in group.localIdentifiers where seen.insert(identifier).inserted {
                identifiers.append(identifier)
            }
        }

        return identifiers
    }

    private static func keepIdentifier(
        for group: DuplicateGroup,
        scoresByIdentifier: [String: Float]
    ) -> String? {
        let scoredIdentifiers = group.localIdentifiers.filter { scoresByIdentifier[$0] != nil }
        let fallbackIdentifier =
            group.recommendedKeepIdentifier
            ?? group.mostRecentIdentifier
            ?? group.localIdentifiers.first

        guard !scoredIdentifiers.isEmpty else {
            return fallbackIdentifier
        }

        return scoredIdentifiers.max { lhs, rhs in
            let lhsScore = scoresByIdentifier[lhs] ?? -.greatestFiniteMagnitude
            let rhsScore = scoresByIdentifier[rhs] ?? -.greatestFiniteMagnitude

            if lhsScore == rhsScore {
                if lhs == fallbackIdentifier {
                    return false
                }

                if rhs == fallbackIdentifier {
                    return true
                }

                return lhs > rhs
            }

            return lhsScore < rhsScore
        }
    }
}
