//
//  ScannerComponents.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import SwiftUI

/// Small badge used for compact summary metrics in the scanner UI.
struct SummaryBadge: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Horizontal strip of preview thumbnails for a duplicate group.
struct DuplicateGroupPreviewStrip: View {
    let group: DuplicateGroup
    let thumbnailLoader: PhotoThumbnailLoader

    private var coverIdentifier: String? {
        group.mostRecentIdentifier ?? group.recommendedKeepIdentifier ?? group.localIdentifiers.first
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if let coverIdentifier {
                AssetThumbnailView(
                    localIdentifier: coverIdentifier,
                    thumbnailLoader: thumbnailLoader,
                    size: CGSize(width: 216, height: 216),
                    cornerRadius: 10
                )
            } else {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.quaternary)
                    .frame(width: 216, height: 216)
                    .overlay {
                        Image(systemName: "photo")
                            .foregroundStyle(.secondary)
                    }
            }

            Text("\(group.count)")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.thinMaterial, in: Capsule())
                .padding(8)
        }
    }
}

/// Badge that visualizes the qualitative strength of a match.
struct MatchQualityBadge: View {
    let quality: ScannerMatchQuality
    var value: Float?
    var highContrast: Bool = false

    var body: some View {
        Text(labelText)
            .font(.caption.weight(.semibold))
            .foregroundStyle(highContrast ? Color.white : quality.tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                highContrast ? quality.tint.opacity(0.30) : quality.tint.opacity(0.14),
                in: Capsule()
            )
            .overlay {
                Capsule()
                    .stroke(
                        highContrast ? quality.tint.opacity(0.88) : quality.tint.opacity(0.45),
                        lineWidth: 1
                    )
            }
    }

    private var labelText: String {
        guard let value else { return quality.title }
        return "\(quality.title) \(String(format: "%.2f", value))"
    }
}

@MainActor
/// Preview wrapper for reusable scanner components.
private struct ScannerComponentsPreview: View {
    private let loader = PhotoThumbnailLoader()
    private let group = DuplicateGroup(
        id: "preview-1|preview-2|preview-3",
        localIdentifiers: ["preview-1", "preview-2", "preview-3"],
        averageDistance: 0.09,
        mostRecentCreationDate: Date(),
        mostRecentIdentifier: "preview-1",
        recommendedKeepIdentifier: "preview-2"
    )

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                SummaryBadge(title: "Groups", value: "4")
                SummaryBadge(title: "Can Remove", value: "11")
                SummaryBadge(title: "Photos", value: "87")
            }

            DuplicateGroupPreviewStrip(group: group, thumbnailLoader: loader)
            MatchQualityBadge(quality: scannerMatchQuality(for: group.averageDistance))
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}

#Preview("Scanner Components") {
    ScannerComponentsPreview()
}
