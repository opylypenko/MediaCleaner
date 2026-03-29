//
//  AssetThumbnailView.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import SwiftUI
import UIKit

/// Controls how a thumbnail image should fill its container.
enum AssetThumbnailContentMode {
    case fill
    case fit
}

/// SwiftUI wrapper that asynchronously renders a cached photo thumbnail.
struct AssetThumbnailView: View {
    let localIdentifier: String
    let thumbnailLoader: PhotoThumbnailLoader
    let size: CGSize
    var cornerRadius: CGFloat = 8
    var contentMode: AssetThumbnailContentMode = .fill

    @Environment(\.displayScale) private var displayScale

    @State private var image: UIImage?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            if let image {
                switch contentMode {
                case .fill:
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                case .fit:
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                }
            } else {
                placeholder
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
        .task(id: taskID) {
            await loadThumbnailIfNeeded()
        }
    }

    private var taskID: String {
        "\(localIdentifier)-\(Int(size.width))x\(Int(size.height))"
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(.quaternary)
            .overlay {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
            }
    }

    @MainActor
    private func loadThumbnailIfNeeded() async {
        guard image == nil else { return }
        isLoading = true

        let pixelSize = CGSize(
            width: max(size.width * displayScale, 1),
            height: max(size.height * displayScale, 1)
        )

        image = await thumbnailLoader.thumbnail(
            for: localIdentifier,
            targetSize: pixelSize
        )
        isLoading = false
    }
}

@MainActor
/// Preview wrapper for exercising thumbnail loading states in Xcode previews.
private struct AssetThumbnailViewPreview: View {
    private let loader = PhotoThumbnailLoader()

    var body: some View {
        VStack(spacing: 12) {
            AssetThumbnailView(
                localIdentifier: "preview-invalid-id",
                thumbnailLoader: loader,
                size: CGSize(width: 120, height: 120),
                cornerRadius: 12
            )

            AssetThumbnailView(
                localIdentifier: "preview-invalid-id",
                thumbnailLoader: loader,
                size: CGSize(width: 220, height: 140),
                cornerRadius: 12,
                contentMode: .fit
            )
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}

#Preview("Asset Thumbnail") {
    AssetThumbnailViewPreview()
}
