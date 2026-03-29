//
//  ArrayChunking.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation

/// Adds a shared helper for splitting arrays into fixed-size chunks.
extension Array {
    func chunked(size: Int) -> [[Element]] {
        guard !isEmpty else { return [] }
        guard size > 0 else { return [self] }

        var chunks: [[Element]] = []
        chunks.reserveCapacity((count + size - 1) / size)

        var start = 0
        while start < count {
            let end = Swift.min(start + size, count)
            chunks.append(Array(self[start..<end]))
            start = end
        }

        return chunks
    }
}
