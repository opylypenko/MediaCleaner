//
//  PairMath.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation

/// Computes pair counts used by scan planning and progress reporting.
enum PairMath {
    static func pairCount(for count: Int) -> Int {
        guard count > 1 else { return 0 }
        return (count * (count - 1)) / 2
    }
}
