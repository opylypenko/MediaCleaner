//
//  DuplicateGroupDetailComponents.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import SwiftUI

/// Metrics panel shown above the duplicate group detail content.
struct DuplicateGroupDetailMetricsPanel: View {
    let identifiersCount: Int
    let removableCount: Int
    let keptCount: Int
    let averageDistance: Float
    let matchQuality: ScannerMatchQuality

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                DuplicateGroupMetricChip(
                    title: "Photos",
                    value: "\(identifiersCount)",
                    tint: .blue
                )
                DuplicateGroupMetricChip(
                    title: "Remove",
                    value: "\(removableCount)",
                    tint: .mint
                )
                DuplicateGroupMetricChip(
                    title: "Match",
                    value: "\(matchQuality.title) \(String(format: "%.2f", averageDistance))",
                    tint: matchQuality.tint
                )
                DuplicateGroupMetricChip(
                    title: "Kept",
                    value: "\(keptCount)",
                    tint: .yellow
                )
            }
        }
    }
}

/// Paged hero preview for browsing photos in a duplicate group.
struct DuplicateGroupDetailHeroPager: View {
    let identifiers: [String]
    let thumbnailLoader: PhotoThumbnailLoader
    let isDeleting: Bool
    let isKept: (String) -> Bool
    let onToggleKeep: (String) -> Void

    @Binding var selectedIndex: Int

    var body: some View {
        GeometryReader { geometry in
            TabView(selection: $selectedIndex) {
                ForEach(Array(identifiers.enumerated()), id: \.element) { index, localIdentifier in
                    AssetThumbnailView(
                        localIdentifier: localIdentifier,
                        thumbnailLoader: thumbnailLoader,
                        size: geometry.size,
                        cornerRadius: 0,
                        contentMode: .fit
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)
                    .overlay(alignment: .topLeading) {
                        if isKept(localIdentifier) {
                            DuplicateGroupKeepBadge()
                                .padding(12)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        guard !isDeleting else { return }
                        onToggleKeep(localIdentifier)
                    }
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Thumbnail strip used to jump between photos in the detail screen.
struct DuplicateGroupDetailThumbnailStrip: View {
    let identifiers: [String]
    let selectedIndex: Int
    let currentPositionLabel: String
    let thumbnailLoader: PhotoThumbnailLoader
    let isDeleting: Bool
    let isKept: (String) -> Bool
    let onSelectIndex: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(currentPositionLabel)
                        .foregroundStyle(Color.white.opacity(0.92))
                }
                .font(.caption)
                .padding(.horizontal)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(identifiers.enumerated()), id: \.element) { index, localIdentifier in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    onSelectIndex(index)
                                }
                            } label: {
                                AssetThumbnailView(
                                    localIdentifier: localIdentifier,
                                    thumbnailLoader: thumbnailLoader,
                                    size: CGSize(width: 64, height: 64),
                                    cornerRadius: 8
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(
                                            index == selectedIndex
                                                ? Color.accentColor
                                                : Color.white.opacity(0.15),
                                            lineWidth: index == selectedIndex ? 3 : 1
                                        )
                                }
                                .overlay(alignment: .bottomLeading) {
                                    if isKept(localIdentifier) {
                                        DuplicateGroupKeepBadge(compact: true)
                                            .padding(4)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(isDeleting)
                            .id(localIdentifier)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                }
            }
            .padding(.top, 10)
            .onChange(of: selectedIndex, initial: true) { _, newValue in
                guard identifiers.indices.contains(newValue) else { return }
                let targetIdentifier = identifiers[newValue]
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(targetIdentifier, anchor: .center)
                }
            }
        }
    }
}

/// Inline banner for success and failure feedback in the detail screen.
struct DuplicateGroupDetailFeedbackBanner: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.caption2)
            .foregroundStyle(Color.white.opacity(0.85))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black.opacity(0.35))
    }
}

/// Small metric chip used inside the duplicate detail metrics panel.
private struct DuplicateGroupMetricChip: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.white.opacity(0.8))
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint.opacity(0.28), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .stroke(tint.opacity(0.85), lineWidth: 1)
        }
    }
}

/// Badge used to mark the currently kept photo in a duplicate group.
private struct DuplicateGroupKeepBadge: View {
    var compact: Bool = false

    var body: some View {
        if compact {
            Image(systemName: "pin.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.yellow)
                .shadow(color: Color.black.opacity(0.65), radius: 2, x: 0, y: 1)
        } else {
            Label("Keep", systemImage: "pin.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.yellow.opacity(0.92), in: Capsule())
        }
    }
}
