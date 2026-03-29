//
//  DuplicateGroupSorting.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Supported sort orders for duplicate groups.
enum DuplicateGroupSortOrder: Sendable {
    case newest
    case largest
    case bestMatch
}

/// Shared sorting rules for duplicate groups across the feature.
enum DuplicateGroupSorting {
    static func sorted(
        _ groups: [DuplicateGroup],
        by order: DuplicateGroupSortOrder
    ) -> [DuplicateGroup] {
        groups.sorted { lhs, rhs in
            compare(lhs, rhs, by: order)
        }
    }

    private static func compare(
        _ lhs: DuplicateGroup,
        _ rhs: DuplicateGroup,
        by order: DuplicateGroupSortOrder
    ) -> Bool {
        switch order {
        case .newest:
            if lhs.mostRecentCreationDate != rhs.mostRecentCreationDate {
                return sortByDate(lhs.mostRecentCreationDate, rhs.mostRecentCreationDate)
            }
            if lhs.count == rhs.count {
                if lhs.averageDistance == rhs.averageDistance {
                    return lhs.id < rhs.id
                }
                return lhs.averageDistance < rhs.averageDistance
            }
            return lhs.count > rhs.count

        case .largest:
            if lhs.count != rhs.count {
                return lhs.count > rhs.count
            }
            if lhs.mostRecentCreationDate != rhs.mostRecentCreationDate {
                return sortByDate(lhs.mostRecentCreationDate, rhs.mostRecentCreationDate)
            }
            if lhs.averageDistance != rhs.averageDistance {
                return lhs.averageDistance < rhs.averageDistance
            }
            return lhs.id < rhs.id

        case .bestMatch:
            if lhs.averageDistance != rhs.averageDistance {
                return lhs.averageDistance < rhs.averageDistance
            }
            if lhs.mostRecentCreationDate != rhs.mostRecentCreationDate {
                return sortByDate(lhs.mostRecentCreationDate, rhs.mostRecentCreationDate)
            }
            if lhs.count != rhs.count {
                return lhs.count > rhs.count
            }
            return lhs.id < rhs.id
        }
    }

    private static func sortByDate(_ lhs: Date?, _ rhs: Date?) -> Bool {
        let lhsDate = lhs ?? .distantPast
        let rhsDate = rhs ?? .distantPast
        return lhsDate > rhsDate
    }
}
