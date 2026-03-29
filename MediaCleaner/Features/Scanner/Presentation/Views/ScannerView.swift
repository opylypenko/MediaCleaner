//
//  ScannerView.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import SwiftUI
import UIKit

/// Main scanner screen that drives scanning and group review flows.
struct ScannerView: View {
    @State private var viewModel: ScannerViewModel
    @State private var selectedGroup: DuplicateGroup?
    private let logger: AppLogChannel
    @Environment(\.openURL) private var openURL

    init(
        viewModel: ScannerViewModel,
        logger: AppLogChannel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.logger = logger
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScannerActionCard(
                        state: actionCardState,
                        matchStrength: $viewModel.matchStrength,
                        onScan: startScan,
                        onOpenSettings: openAppSettings
                    )
                    ScannerGroupsCard(
                        state: groupsSectionState,
                        groupSortOption: $viewModel.groupSortOption,
                        thumbnailLoader: viewModel.photoThumbnailLoader,
                        selectedGroup: $selectedGroup
                    )
                }
                .padding()
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await loadInitialState() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                logger.errorMemory("System memory warning received")
                viewModel.handleMemoryWarning()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                logger.noticeMemory("App entered background. isScanning=\(viewModel.isScanning)")
            }
            .fullScreenCover(item: $selectedGroup) { group in
                NavigationStack {
                    DuplicateGroupDetailView(
                        group: group,
                        thumbnailLoader: viewModel.photoThumbnailLoader,
                        onDeleteSelected: deleteSelected
                    )
                }
            }
        }
    }

    private var actionCardState: ScannerActionCardState {
        ScannerActionCardState(
            lastScanSummary: viewModel.lastScanSummary,
            statusText: viewModel.statusText,
            isScanning: viewModel.isScanning,
            canReadLibrary: viewModel.authorizationState.canReadLibrary,
            scanOverallProgressFraction: viewModel.scanOverallProgressFraction,
            matchStrengthLabel: viewModel.matchStrengthLabel,
            similarityThreshold: viewModel.currentSimilarityThreshold,
            showsSettingsAccessFallback: !viewModel.authorizationState.canReadLibrary
                && viewModel.authorizationState != .notDetermined
        )
    }

    private var groupsSectionState: ScannerGroupsSectionState {
        ScannerGroupsSectionState(
            groups: viewModel.duplicateGroups,
            isScanning: viewModel.isScanning
        )
    }

    private func startScan() {
        Task {
            await viewModel.scanLibrary()
        }
    }

    private func loadInitialState() async {
        logger.notice("ScannerView appeared")
        await viewModel.preparePhotoLibraryAccessOnLaunch()
    }

    private func deleteSelected(_ localIdentifiers: [String]) async -> ScannerDeletionFeedback {
        await viewModel.deleteAssets(localIdentifiers: localIdentifiers)
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }
}

/// Action card that shows scan status, controls, and progress.
private struct ScannerActionCard: View {
    let state: ScannerActionCardState
    @Binding var matchStrength: Double
    let onScan: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let summary = state.lastScanSummary {
                ScannerLastScanSummarySection(summary: summary)
                    .padding(.bottom, 4)
            }

            HStack(spacing: 12) {
                if state.showsStatusText {
                    Text(state.statusText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)

                if let scanProgressPercentText = state.scanProgressPercentText {
                    Text(scanProgressPercentText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    Button(state.scanButtonTitle, action: onScan)
                        .buttonStyle(.borderedProminent)
                        .disabled(!state.canStartScan)
                }
            }

            if state.showsProgress {
                ProgressView(value: state.scanOverallProgressFraction)
                    .progressViewStyle(.linear)
                    .controlSize(.small)
                    .animation(.linear(duration: 0.2), value: state.scanOverallProgressFraction)
            }

            if state.showsMatchingControl {
                ScannerMatchingControl(
                    matchStrength: $matchStrength,
                    matchStrengthLabel: state.matchStrengthLabel,
                    currentSimilarityThreshold: state.similarityThreshold
                )
            }

            if state.showsSettingsAccessFallback {
                ScannerSettingsAccessFallback(onOpenSettings: onOpenSettings)
                    .padding(.top, 2)
            }
        }
        .scannerCardStyle(horizontalPadding: 12, verticalPadding: 10)
    }
}

/// Compact section that summarizes the most recent completed scan.
private struct ScannerLastScanSummarySection: View {
    let summary: ScannerLastScanSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Last Scan")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    SummaryBadge(title: "Groups", value: "\(summary.groupsCount)")
                    SummaryBadge(title: "Can Remove", value: "\(summary.removablePhotosCount)")
                    SummaryBadge(title: "Photos", value: "\(summary.analyzedPhotosCount)")
                    SummaryBadge(title: "Time", value: formattedDuration(summary.elapsedMilliseconds))
                }
            }
        }
    }

    private func formattedDuration(_ milliseconds: Int) -> String {
        let seconds = Double(milliseconds) / 1_000
        return String(format: "%.1fs", seconds)
    }
}

/// Matching-sensitivity control shown when the scanner is idle.
private struct ScannerMatchingControl: View {
    @Binding var matchStrength: Double
    let matchStrengthLabel: String
    let currentSimilarityThreshold: Float

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Matching")
                Spacer()
                Text(
                    "\(matchStrengthLabel) (\(String(format: "%.2f", currentSimilarityThreshold)))"
                )
                .foregroundStyle(.secondary)
            }
            .font(.caption)

            Slider(value: $matchStrength, in: 0...1)

            HStack {
                Text("Stronger")
                Spacer()
                Text("Weaker")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }
}

/// Fallback panel that guides the user to Settings when access is denied.
private struct ScannerSettingsAccessFallback: View {
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Photo access is turned off", systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)

            Text("Enable access in Settings to scan your photo library.")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Button("Open Settings", action: onOpenSettings)
                .buttonStyle(.bordered)
        }
    }
}

/// Groups section container for duplicate results and related hints.
private struct ScannerGroupsCard: View {
    let state: ScannerGroupsSectionState
    @Binding var groupSortOption: ScannerGroupSortOption
    let thumbnailLoader: PhotoThumbnailLoader
    @Binding var selectedGroup: DuplicateGroup?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Groups")
                .font(.headline)

            if state.isEmpty {
                Text(state.emptyStateMessage)
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
            } else {
                ScannerGroupsSortSection(groupSortOption: $groupSortOption)

                if state.showsScanningHint {
                    Text("New groups will appear while the scan continues.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(state.groups) { group in
                            ScannerGroupCard(
                                group: group,
                                thumbnailLoader: thumbnailLoader,
                                onSelect: {
                                    selectedGroup = group
                                }
                            )
                        }
                    }
                }

                Text("Tap a group to review photos.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .scannerCardStyle()
    }
}

/// Sort control shown above the duplicate groups list.
private struct ScannerGroupsSortSection: View {
    @Binding var groupSortOption: ScannerGroupSortOption

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sort Groups")
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker("Sort groups", selection: $groupSortOption) {
                ForEach(ScannerGroupSortOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
        }
    }
}

/// Card row that renders one duplicate group in the scanner list.
private struct ScannerGroupCard: View {
    let group: DuplicateGroup
    let thumbnailLoader: PhotoThumbnailLoader
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                DuplicateGroupPreviewStrip(
                    group: group,
                    thumbnailLoader: thumbnailLoader
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(group.count) similar photos")
                        .font(.subheadline.weight(.semibold))
                    MatchQualityBadge(
                        quality: scannerMatchQuality(for: group.averageDistance),
                        value: group.averageDistance
                    )
                }
            }
            .padding(12)
            .frame(width: 240, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.6 : 1)
    }

    private var isDisabled: Bool {
        group.localIdentifiers.count <= 1 && group.isPreviewOnly
    }
}

private extension View {
    func scannerCardStyle(
        horizontalPadding: CGFloat = 16,
        verticalPadding: CGFloat = 16
    ) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}

#Preview {
    ScannerComposer.makeScannerView(container: AppContainerFactory.makeLive())
}
