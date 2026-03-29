//
//  DuplicateGroupDetailView.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import SwiftUI

/// Screen for reviewing one duplicate group and deleting selected photos.
struct DuplicateGroupDetailView: View {
    let group: DuplicateGroup
    let thumbnailLoader: PhotoThumbnailLoader
    let onDeleteSelected: @MainActor ([String]) async -> ScannerDeletionFeedback

    @Environment(\.dismiss) private var dismiss

    @State private var detailState: DuplicateGroupDetailState
    @State private var isDeletingNonKept = false
    @State private var showDeleteNonKeptConfirmation = false

    init(
        group: DuplicateGroup,
        thumbnailLoader: PhotoThumbnailLoader,
        onDeleteSelected: @escaping @MainActor ([String]) async -> ScannerDeletionFeedback
    ) {
        self.group = group
        self.thumbnailLoader = thumbnailLoader
        self.onDeleteSelected = onDeleteSelected
        _detailState = State(initialValue: DuplicateGroupDetailState(group: group))
    }

    private var groupMatchQuality: ScannerMatchQuality {
        scannerMatchQuality(for: group.averageDistance)
    }

    private var toolbarState: DuplicateGroupDetailToolbarState {
        DuplicateGroupDetailToolbarState(
            detailState: detailState,
            isDeleting: isDeletingNonKept
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if detailState.shouldShowEmptyState {
                Spacer()
                Text("No photos in this group")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                DuplicateGroupDetailMetricsPanel(
                    identifiersCount: detailState.identifiers.count,
                    removableCount: detailState.removableCount,
                    keptCount: detailState.keptCount,
                    averageDistance: group.averageDistance,
                    matchQuality: groupMatchQuality
                )
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 6)

                DuplicateGroupDetailHeroPager(
                    identifiers: detailState.identifiers,
                    thumbnailLoader: thumbnailLoader,
                    isDeleting: isDeletingNonKept,
                    isKept: detailState.isKept,
                    onToggleKeep: { detailState.toggleKeep(for: $0) },
                    selectedIndex: $detailState.selectedIndex
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                DuplicateGroupDetailThumbnailStrip(
                    identifiers: detailState.identifiers,
                    selectedIndex: detailState.selectedIndex,
                    currentPositionLabel: detailState.currentPositionLabel,
                    thumbnailLoader: thumbnailLoader,
                    isDeleting: isDeletingNonKept,
                    isKept: detailState.isKept,
                    onSelectIndex: { detailState.setSelectedIndex($0) }
                )
                    .background(.ultraThinMaterial)
            }

            if let feedbackMessage = detailState.feedbackMessage {
                DuplicateGroupDetailFeedbackBanner(message: feedbackMessage)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("Group Preview")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Close") {
                    dismiss()
                }
            }

            if toolbarState.showsActions, let currentIdentifier = detailState.currentIdentifier {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(toolbarState.keepButtonTitle) {
                        detailState.toggleKeep(for: currentIdentifier)
                    }
                    .disabled(!toolbarState.canToggleKeep)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        showDeleteNonKeptConfirmation = true
                    } label: {
                        if isDeletingNonKept {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text(toolbarState.deleteButtonTitle)
                        }
                    }
                    .tint(.red)
                    .disabled(!toolbarState.canDelete)
                }
            }
        }
        .confirmationDialog(
            "Delete non-kept photos?",
            isPresented: $showDeleteNonKeptConfirmation,
            titleVisibility: .visible
        ) {
            Button(toolbarState.confirmationButtonTitle, role: .destructive) {
                Task {
                    await deleteNonKeptAssets()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
    }

    @MainActor
    private func deleteNonKeptAssets() async {
        guard !isDeletingNonKept else { return }

        let identifiersToDelete = detailState.nonKeptIdentifiers
        guard !identifiersToDelete.isEmpty else {
            detailState.setFeedbackMessage("No photos marked for deletion.")
            return
        }

        isDeletingNonKept = true
        let feedback = await onDeleteSelected(identifiersToDelete)
        isDeletingNonKept = false
        detailState.setFeedbackMessage(feedback.message)

        guard feedback.didSucceed else { return }

        let shouldDismiss = detailState.applyDeletion(of: identifiersToDelete)
        guard !shouldDismiss else {
            dismiss()
            return
        }
    }
}

@MainActor
/// Preview host for the duplicate group detail screen.
private struct DuplicateGroupDetailViewPreview: View {
    private let loader = PhotoThumbnailLoader()
    private let group = DuplicateGroup(
        id: "preview-1|preview-2|preview-3|preview-4",
        localIdentifiers: ["preview-1", "preview-2", "preview-3", "preview-4"],
        averageDistance: 0.11,
        mostRecentCreationDate: Date(),
        mostRecentIdentifier: "preview-1",
        recommendedKeepIdentifier: "preview-2"
    )

    var body: some View {
        NavigationStack {
            DuplicateGroupDetailView(
                group: group,
                thumbnailLoader: loader,
                onDeleteSelected: { identifiers in
                    .init(
                        didSucceed: true,
                        removedCount: identifiers.count,
                        physicallyAffectedCount: 0,
                        isDebugSimulation: true,
                        message: "Preview removed \(identifiers.count)"
                    )
                }
            )
        }
    }
}

#Preview("Duplicate Group Detail") {
    DuplicateGroupDetailViewPreview()
}
