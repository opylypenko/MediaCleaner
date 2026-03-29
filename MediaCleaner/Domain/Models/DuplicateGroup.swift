//
//  DuplicateGroup.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation

/// Presentation-ready group of similar photos with one kept original.
struct DuplicateGroup: Identifiable, Equatable, Sendable {
    let id: String
    let localIdentifiers: [String]
    let totalCount: Int
    let averageDistance: Float
    let pairDistances: [Float]
    let mostRecentCreationDate: Date?
    let mostRecentIdentifier: String?
    let recommendedKeepIdentifier: String?

    init(
        id: String,
        localIdentifiers: [String],
        totalCount: Int? = nil,
        averageDistance: Float,
        pairDistances: [Float] = [],
        mostRecentCreationDate: Date?,
        mostRecentIdentifier: String?,
        recommendedKeepIdentifier: String?
    ) {
        self.id = id
        self.localIdentifiers = localIdentifiers
        self.totalCount = max(totalCount ?? localIdentifiers.count, localIdentifiers.count)
        self.averageDistance = averageDistance
        self.pairDistances = pairDistances
        self.mostRecentCreationDate = mostRecentCreationDate
        self.mostRecentIdentifier = mostRecentIdentifier
        self.recommendedKeepIdentifier = recommendedKeepIdentifier
    }

    var count: Int {
        totalCount
    }

    var isPreviewOnly: Bool {
        localIdentifiers.count < totalCount
    }

    var bestDistance: Float {
        pairDistances.min() ?? averageDistance
    }
}
