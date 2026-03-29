//
//  MediaAssetSummary.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation

/// Lightweight description of a photo used by scanner screens.
struct MediaAssetSummary: Identifiable, Sendable {
    let id: String
    let creationDate: Date?
    let pixelWidth: Int
    let pixelHeight: Int
    let estimatedBytes: Int64
}
