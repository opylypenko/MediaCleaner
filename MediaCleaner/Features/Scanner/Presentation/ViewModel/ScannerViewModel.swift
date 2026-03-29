//
//  ScannerViewModel.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Foundation
import Observation
import Photos

/// Main scanner flow model that owns permissions, scanning, caching, and deletion.
@MainActor
@Observable
final class ScannerViewModel {
    private struct ScanInputs {
        let assets: [PHAsset]
        let threshold: Float
        let pairsLimit: Int
        let scanSessionID: String
        let previousGroups: [DuplicateGroup]
        let shouldForceFullAnalysis: Bool
    }

    private struct LocalGroupRemovalResult {
        let removedCount: Int
        let groups: [DuplicateGroup]
    }

    var authorizationState: PhotoLibraryAuthorizationState
    var isScanning = false
    var isDeleting = false
    var statusText = "Ready to scan your library."
    var scanProgress: VisionScanProgress?
    var scanOverallProgressFraction: Double = 0
    var duplicateGroups: [DuplicateGroup] = []
    var groupSortOption: ScannerGroupSortOption = .newest {
        didSet {
            guard oldValue != groupSortOption else { return }
            applyCurrentGroupSort()
        }
    }
    var matchStrength = 0.28 {
        didSet {
            let clamped = min(max(self.matchStrength, 0), 1)
            if self.matchStrength != clamped {
                self.matchStrength = clamped
                return
            }

            guard oldValue != self.matchStrength else { return }
            self.persistMatchStrength(self.matchStrength)
        }
    }
    var lastVisionReport: VisionScanReport?

    var lastScanSummary: ScannerLastScanSummary? {
        guard let report = lastVisionReport else { return nil }
        let analyzedPhotos = max(lastScanInputAssetCount, report.inputAssetCount)
        let removable = report.duplicateGroups.reduce(0) { partial, group in
            partial + max(group.count - 1, 0)
        }

        return ScannerLastScanSummary(
            groupsCount: report.duplicateGroups.count,
            removablePhotosCount: removable,
            analyzedPhotosCount: analyzedPhotos,
            elapsedMilliseconds: report.elapsedMilliseconds
        )
    }

    var matchStrengthLabel: String {
        switch matchStrength {
        case ..<0.2:
            return "Very Strong"
        case ..<0.4:
            return "Strong"
        case ..<0.65:
            return "Balanced"
        case ..<0.85:
            return "Flexible"
        default:
            return "Very Flexible"
        }
    }

    var currentSimilarityThreshold: Float {
        similarityThreshold
    }

    @ObservationIgnored
    private let photoLibraryService: PhotoLibraryServiceProtocol

    @ObservationIgnored
    let photoThumbnailLoader: PhotoThumbnailLoader

    @ObservationIgnored
    private let duplicateDetector: VisionDuplicateDetecting

    @ObservationIgnored
    private let assetIndexingService: AssetIndexingServiceProtocol

    @ObservationIgnored
    private let cacheSession: ScannerCacheSession

    @ObservationIgnored
    private let logger: AppLogChannel

    @ObservationIgnored
    private let configuration: ScannerScanConfiguration

    @ObservationIgnored
    private var similarityThreshold: Float {
        configuration.similarityThreshold(for: matchStrength)
    }

    @ObservationIgnored
    private var progressWeights: ScannerProgressWeights {
        configuration.progress
    }

    @ObservationIgnored
    private var groupPresentation: ScannerGroupPresentationBuilder {
        ScannerGroupPresentationBuilder(
            threshold: similarityThreshold,
            sortOrder: groupSortOption.sortOrder,
            inScanPreviewGroupsLimit: configuration.inScanPreviewGroupsLimit,
            finalGroupsLimit: configuration.finalGroupsLimit,
            finalGroupIdentifiersLimit: configuration.finalGroupIdentifiersLimit
        )
    }

    @ObservationIgnored
    private var lastScanInputAssetCount = 0

    @ObservationIgnored
    private let progressLogger: ScannerProgressLogger

    @ObservationIgnored
    private let matchStrengthStore: ScannerMatchStrengthStore

    init(
        photoLibraryService: PhotoLibraryServiceProtocol,
        photoThumbnailLoader: PhotoThumbnailLoader,
        duplicateDetector: VisionDuplicateDetecting,
        assetIndexingService: AssetIndexingServiceProtocol,
        scanCacheStore: ScannerCacheStore,
        logger: AppLogChannel,
        configuration: ScannerScanConfiguration,
        defaults: UserDefaults
    ) {
        self.photoLibraryService = photoLibraryService
        self.photoThumbnailLoader = photoThumbnailLoader
        self.duplicateDetector = duplicateDetector
        self.assetIndexingService = assetIndexingService
        self.logger = logger
        self.configuration = configuration
        self.cacheSession = ScannerCacheSession(store: scanCacheStore)
        self.progressLogger = ScannerProgressLogger(logger: logger)
        self.matchStrengthStore = ScannerMatchStrengthStore(defaults: defaults)
        self.authorizationState = photoLibraryService.currentAuthorizationState()
        applyPersistedMatchStrengthIfNeeded()
    }

    func preparePhotoLibraryAccessOnLaunch() async {
        logger.notice("preparePhotoLibraryAccessOnLaunch started")
        authorizationState = photoLibraryService.currentAuthorizationState()
        let stateOnLaunch = self.authorizationState.rawValue
        logger.debug("Authorization state on launch: \(stateOnLaunch)")
        let thresholdText = String(format: "%.2f", self.similarityThreshold)
        logger.notice(
            "Current similarity threshold is \(thresholdText). This is the matching sensitivity value (lower=stricter, higher=more flexible)."
        )

        if authorizationState.canReadLibrary {
            if !(await self.loadCachedGroupsIfNeeded()) {
                statusText = "Ready to scan your library."
            }
            logger.notice("preparePhotoLibraryAccessOnLaunch finished: access already granted")
            return
        }

        if authorizationState == .notDetermined {
            statusText = "Requesting photo library access..."
            logger.notice("Photo authorization request started")
            authorizationState = await photoLibraryService.requestAuthorization()
            let granted = authorizationState.canReadLibrary
            logger.notice("Photo authorization request finished. granted=\(granted)")
        }

        if authorizationState.canReadLibrary {
            if !(await self.loadCachedGroupsIfNeeded()) {
                statusText = "Access granted. You can start scanning."
            }
            logger.notice("Photo library access granted")
        } else {
            statusText = "Photo library access is required. Enable it in Settings."
            let deniedState = self.authorizationState.rawValue
            logger.error("Photo library access denied or restricted: \(deniedState)")
        }
        logger.notice("preparePhotoLibraryAccessOnLaunch finished")
    }

    func scanLibrary() async {
        if !authorizationState.canReadLibrary {
            await preparePhotoLibraryAccessOnLaunch()
        }

        guard authorizationState.canReadLibrary else {
            logger.error("Scan blocked due to missing photo permission")
            return
        }

        let inMemoryBaselineGroups = duplicateGroups
        prepareForScan()
        defer {
            isScanning = false
        }

        // Gather the raw scan inputs first:
        // PhotoKit assets, the current matching threshold, and the baseline groups
        // we may reuse for incremental/no-change paths.
        guard let scanInputs = await makeScanInputs(using: inMemoryBaselineGroups) else {
            return
        }

        // Refresh lightweight index metadata before deciding whether this scan can stay
        // incremental or needs a full Vision pass.
        let indexSummary = await rebuildIndexSummary(
            for: scanInputs.assets,
            scanSessionID: scanInputs.scanSessionID
        )
        let analysisPlan = makeAnalysisPlan(
            with: scanInputs,
            indexSummary: indexSummary
        )

        if analysisPlan.mode == .noChanges {
            await applyNoChangesPlan(analysisPlan, threshold: scanInputs.threshold)
            return
        }

        let report = await analyzeDuplicates(
            using: analysisPlan,
            threshold: scanInputs.threshold,
            pairsLimit: scanInputs.pairsLimit
        )
        await finalizeScanResult(report, using: analysisPlan)
    }

    func deleteAssets(localIdentifiers: [String]) async -> ScannerDeletionFeedback {
        let uniqueIdentifiers = uniqueDeletionIdentifiers(from: localIdentifiers)
        guard !uniqueIdentifiers.isEmpty else {
            return emptyDeletionFeedback()
        }

        isDeleting = true
        defer { isDeleting = false }

        do {
            return try await performDeletion(for: uniqueIdentifiers)
        } catch {
            return deletionFailureFeedback(for: error)
        }
    }

    private func removeFromLocalGroups(localIdentifiers: Set<String>) async -> Int {
        guard !localIdentifiers.isEmpty else { return 0 }

        var removedCount = 0
        var updatedGroups: [DuplicateGroup] = []
        let threshold = lastVisionReport?.threshold ?? similarityThreshold

        for group in duplicateGroups {
            let result = await updatedGroupsAfterRemovingIdentifiers(
                from: group,
                removedIdentifiers: localIdentifiers,
                threshold: threshold
            )
            removedCount += result.removedCount
            updatedGroups.append(contentsOf: result.groups)
        }

        persistLocalGroupsAfterDeletion(updatedGroups)
        await persistCachedGroupsAfterDeletion(updatedGroups)
        return removedCount
    }

    private func persistLocalGroupsAfterDeletion(_ groups: [DuplicateGroup]) {
        let sortedUpdatedGroups = groupPresentation.sortedGroupsForDisplay(groups)
        duplicateGroups = sortedUpdatedGroups
        if let report = lastVisionReport {
            lastVisionReport = report.replacingDuplicateGroups(sortedUpdatedGroups)
        }
    }

    private func persistCachedGroupsAfterDeletion(_ groups: [DuplicateGroup]) async {
        let sortedUpdatedGroups = groupPresentation.sortedGroupsForDisplay(groups)
        await persistCachedGroups(
            sortedUpdatedGroups,
            threshold: lastVisionReport?.threshold ?? cacheSession.lastKnownThreshold ?? similarityThreshold
        )
    }

    private func updatedGroupsAfterRemovingIdentifiers(
        from group: DuplicateGroup,
        removedIdentifiers: Set<String>,
        threshold: Float
    ) async -> LocalGroupRemovalResult {
        let remaining = group.localIdentifiers.filter { !removedIdentifiers.contains($0) }
        let removedCount = group.localIdentifiers.count - remaining.count

        if removedCount == 0 {
            return LocalGroupRemovalResult(removedCount: 0, groups: [group])
        }

        guard remaining.count > 1 else {
            return LocalGroupRemovalResult(removedCount: removedCount, groups: [])
        }

        let recalculatedGroups = await recalculateGroupsAfterDeletion(
            identifiers: remaining.sorted(),
            threshold: threshold
        )

        return LocalGroupRemovalResult(
            removedCount: removedCount,
            groups: recalculatedGroups
        )
    }

    private func performDeletion(for uniqueIdentifiers: [String]) async throws -> ScannerDeletionFeedback {
        let result = try await photoLibraryService.deleteAssets(localIdentifiers: uniqueIdentifiers)
        await removeDeletedAssetsFromIndexIfNeeded(
            localIdentifiers: uniqueIdentifiers,
            mode: result.mode
        )

        let removedCount = await removeFromLocalGroups(localIdentifiers: Set(uniqueIdentifiers))
        logger.notice(
            "Delete completed. requested=\(uniqueIdentifiers.count) removedFromUI=\(removedCount) affected=\(result.affectedCount) mode=\(String(describing: result.mode))"
        )

        let feedback = deletionSuccessFeedback(
            removedCount: removedCount,
            result: result
        )
        statusText = feedback.message
        return feedback
    }

    private func removeDeletedAssetsFromIndexIfNeeded(
        localIdentifiers: [String],
        mode: PhotoDeletionMode
    ) async {
        guard mode == .executed else { return }

        do {
            let removedFromIndex = try await assetIndexingService.removeFromIndex(
                localIdentifiers: localIdentifiers
            )
            logger.debug(
                "Index cleanup complete. requested=\(localIdentifiers.count) removedFromIndex=\(removedFromIndex)"
            )
        } catch {
            logger.error("Index cleanup failed: \(error.localizedDescription)")
        }
    }

    private func uniqueDeletionIdentifiers(from localIdentifiers: [String]) -> [String] {
        Array(Set(localIdentifiers))
    }

    private func emptyDeletionFeedback() -> ScannerDeletionFeedback {
        logger.debug("Delete requested with empty selection")
        return ScannerDeletionFeedback(
            didSucceed: false,
            removedCount: 0,
            physicallyAffectedCount: 0,
            isDebugSimulation: false,
            message: "No photos selected."
        )
    }

    private func deletionSuccessFeedback(
        removedCount: Int,
        result: PhotoDeletionResult
    ) -> ScannerDeletionFeedback {
        let message: String
        switch result.mode {
        case .debugSimulation:
            message = "Removed \(removedCount) photos from the preview list."
        case .executed:
            message = "Deleted \(result.affectedCount) photos from library."
        }

        return ScannerDeletionFeedback(
            didSucceed: true,
            removedCount: removedCount,
            physicallyAffectedCount: result.affectedCount,
            isDebugSimulation: result.mode == .debugSimulation,
            message: message
        )
    }

    private func deletionFailureFeedback(for error: Error) -> ScannerDeletionFeedback {
        let message = "Failed to delete photos: \(error.localizedDescription)"
        statusText = message
        logger.error("Delete failed: \(error.localizedDescription)")

        return ScannerDeletionFeedback(
            didSucceed: false,
            removedCount: 0,
            physicallyAffectedCount: 0,
            isDebugSimulation: false,
            message: message
        )
    }

    private func recalculateGroupsAfterDeletion(
        identifiers: [String],
        threshold: Float
    ) async -> [DuplicateGroup] {
        let assets = await photoLibraryService.fetchAssets(localIdentifiers: identifiers)
        guard assets.count > 1 else { return [] }

        let report = await duplicateDetector.analyze(
            in: assets,
            similarityThreshold: threshold,
            closestPairsLimit: 0,
            progress: nil,
            partialGroups: nil
        )

        return report.duplicateGroups
    }

    private func prepareForScan() {
        progressLogger.beginScan()
        isScanning = true
        duplicateGroups = []
        scanProgress = nil
        scanOverallProgressFraction = 0
        logger.debugMemory("Scan prepared")
    }

    private func makeScanInputs(using baselineGroups: [DuplicateGroup]) async -> ScanInputs? {
        statusText = "Loading full photo library..."
        let assetFetchStartedAt = Date()
        // `assets` are PhotoKit references (`PHAsset`), not decoded images.
        // We fetch the full list once and pass those handles through indexing + Vision.
        let assets = await photoLibraryService.fetchAllImageAssets()
        logger.notice(
            "Photo fetch complete. assets=\(assets.count) elapsed=\(Int(Date().timeIntervalSince(assetFetchStartedAt) * 1_000))ms"
        )
        logger.debugMemory("After photo fetch")
        lastScanInputAssetCount = assets.count

        guard !assets.isEmpty else {
            await handleEmptyLibraryDuringScan()
            return nil
        }

        let threshold = similarityThreshold
        let pairsLimit = configuration.closestPairsLimit
        // Prefer the last completed report as the scan baseline. If there is no report yet,
        // fall back to the groups currently shown in memory.
        let previousGroups = lastVisionReport?.duplicateGroups ?? baselineGroups
        // A threshold change invalidates any previous grouping assumptions, so we force a
        // full re-analysis instead of trying to merge with cached/in-memory results.
        let shouldForceFullAnalysis = hasThresholdChanged(
            previous: cacheSession.lastKnownThreshold,
            current: threshold
        )
        let thresholdText = String(format: "%.3f", threshold)

        logger.notice(
            "Scan configured. assets=\(assets.count) threshold=\(thresholdText) closestPairs=\(pairsLimit)"
        )

        return ScanInputs(
            assets: assets,
            threshold: threshold,
            pairsLimit: pairsLimit,
            scanSessionID: UUID().uuidString,
            previousGroups: previousGroups,
            shouldForceFullAnalysis: shouldForceFullAnalysis
        )
    }

    private func handleEmptyLibraryDuringScan() async {
        statusText = "No photos found in your library."
        logger.notice("Scan finished early: no assets in library")
        await cacheSession.clear()
        lastVisionReport = nil
    }

    private func rebuildIndexSummary(
        for assets: [PHAsset],
        scanSessionID: String
    ) async -> AssetIndexingSummary? {
        do {
            let summary = try await assetIndexingService.rebuildIndex(
                with: assets,
                scanSessionID: scanSessionID,
                batchSize: configuration.indexingBatchSize,
                progress: { [weak self] progress in
                    self?.updateIndexingProgress(progress)
                }
            )
            logger.debug(
                "Index sync complete. indexed=\(summary.indexedAssets) changed=\(summary.changedAssetCount) staleRemoved=\(summary.removedStaleAssets) rescanCandidates=\(summary.recommendedRescanIdentifiers.count) totalIndexed=\(summary.totalIndexedAssetsAfterSync) batches=\(summary.batchCount) elapsed=\(summary.elapsedMilliseconds)ms"
            )
            logger.debugMemory("After index sync")
            return summary
        } catch {
            logger.error("Index sync failed: \(error.localizedDescription)")
            return nil
        }
    }

    private func updateIndexingProgress(_ progress: AssetIndexingProgress) {
        guard isScanning else { return }
        let mappedFraction = ScannerProgressMapper.indexingOverallFraction(
            for: progress,
            weights: progressWeights
        )
        scanOverallProgressFraction = max(scanOverallProgressFraction, mappedFraction)
        statusText = ScannerProgressMapper.indexingUserFacingStatus()
    }

    private func makeAnalysisPlan(
        with scanInputs: ScanInputs,
        indexSummary: AssetIndexingSummary?
    ) -> ScannerAnalysisPlan {
        let analysisPlan = ScannerAnalysisPlanner.makePlan(
            allAssets: scanInputs.assets,
            existingGroups: scanInputs.previousGroups,
            indexSummary: indexSummary,
            hasKnownPreviousResult: lastVisionReport != nil
                || !scanInputs.previousGroups.isEmpty
                || cacheSession.hasCachedSnapshot,
            forceFullAnalysis: scanInputs.shouldForceFullAnalysis,
            incrementalFallbackCoverageThreshold: configuration.incrementalFallbackCoverageThreshold
        )
        logger.notice(
            "Analysis plan. mode=\(String(describing: analysisPlan.mode)) analyzeAssets=\(analysisPlan.assetsToAnalyze.count) candidateAssets=\(analysisPlan.candidateCount) baselineGroups=\(analysisPlan.baselineGroups.count) forceFull=\(scanInputs.shouldForceFullAnalysis)"
        )
        return analysisPlan
    }

    private func applyNoChangesPlan(
        _ analysisPlan: ScannerAnalysisPlan,
        threshold: Float
    ) async {
        let visibleBaselineGroups = groupPresentation.groupsMatchingThreshold(
            analysisPlan.baselineGroups
        )
        let sortedBaselineGroups = groupPresentation.sortedGroupsForDisplay(
            visibleBaselineGroups
        )
        duplicateGroups = sortedBaselineGroups
        await persistCachedGroups(sortedBaselineGroups, threshold: threshold)
        if let report = lastVisionReport {
            lastVisionReport = report.replacingDuplicateGroups(sortedBaselineGroups)
        }
        scanProgress = nil
        scanOverallProgressFraction = 1

        if sortedBaselineGroups.isEmpty {
            statusText = "No new changes since last scan."
        } else {
            statusText = "Library unchanged. \(sortedBaselineGroups.count) groups available."
        }
        logger.notice("Incremental scan skipped Vision: no impacted candidates")
    }

    private func analyzeDuplicates(
        using analysisPlan: ScannerAnalysisPlan,
        threshold: Float,
        pairsLimit: Int
    ) async -> VisionScanReport {
        let shouldMergeWithBaseline = analysisPlan.mode == .incremental
        statusText = "Pre-filtering assets..."

        return await duplicateDetector.analyze(
            in: analysisPlan.assetsToAnalyze,
            similarityThreshold: threshold,
            closestPairsLimit: pairsLimit,
            progress: { [weak self] progress in
                self?.updateAnalysisProgress(progress)
            },
            partialGroups: { [weak self] groups in
                self?.updatePartialGroups(
                    groups,
                    baselineGroups: analysisPlan.baselineGroups,
                    shouldMergeWithBaseline: shouldMergeWithBaseline
                )
            }
        )
    }

    private func updateAnalysisProgress(_ progress: VisionScanProgress) {
        scanProgress = progress
        let mappedFraction = ScannerProgressMapper.analysisOverallFraction(
            progress: progress,
            weights: progressWeights
        )
        scanOverallProgressFraction = mappedFraction
        statusText = ScannerProgressMapper.analysisUserFacingStatus(for: progress)
        progressLogger.logIfNeeded(progress, overallFraction: mappedFraction)
    }

    private func updatePartialGroups(
        _ groups: [DuplicateGroup],
        baselineGroups: [DuplicateGroup],
        shouldMergeWithBaseline: Bool
    ) {
        guard isScanning else { return }
        let visibleGroups = previewGroups(
            from: groups,
            baselineGroups: baselineGroups,
            shouldMergeWithBaseline: shouldMergeWithBaseline
        )
        duplicateGroups = visibleGroups
    }

    private func previewGroups(
        from groups: [DuplicateGroup],
        baselineGroups: [DuplicateGroup],
        shouldMergeWithBaseline: Bool
    ) -> [DuplicateGroup] {
        let sourceGroups: [DuplicateGroup]
        if shouldMergeWithBaseline {
            sourceGroups = baselineGroups + groups
        } else {
            sourceGroups = groups
        }

        let visibleGroups = groupPresentation.groupsMatchingThreshold(sourceGroups)
        let sortedGroups = groupPresentation.sortedGroupsForDisplay(visibleGroups)
        return groupPresentation.inScanPreviewGroups(from: sortedGroups)
    }

    private func finalizeScanResult(
        _ report: VisionScanReport,
        using analysisPlan: ScannerAnalysisPlan
    ) async {
        let finalGroups = resolvedFinalGroups(from: report, using: analysisPlan)
        let compactFinalGroups = groupPresentation.compactFinalGroups(finalGroups)
        duplicateGroups = compactFinalGroups

        let finalReport = report.replacingDuplicateGroups(compactFinalGroups)
        lastVisionReport = finalReport
        await persistCachedGroups(compactFinalGroups, threshold: finalReport.threshold)
        scanProgress = nil
        scanOverallProgressFraction = 1
        logScanReport(finalReport)

        if compactFinalGroups.isEmpty {
            statusText = "No similar photos found."
        } else {
            statusText = "Found \(compactFinalGroups.count) groups of similar photos."
        }
    }

    private func resolvedFinalGroups(
        from report: VisionScanReport,
        using analysisPlan: ScannerAnalysisPlan
    ) -> [DuplicateGroup] {
        let sourceGroups: [DuplicateGroup]
        if analysisPlan.mode == .incremental {
            sourceGroups = analysisPlan.baselineGroups + report.duplicateGroups
        } else {
            sourceGroups = report.duplicateGroups
        }

        let visibleGroups = groupPresentation.groupsMatchingThreshold(sourceGroups)
        return groupPresentation.sortedGroupsForDisplay(visibleGroups)
    }

    private func hasThresholdChanged(previous: Float?, current: Float) -> Bool {
        guard let previous else { return false }
        return abs(previous - current) > 0.001
    }

    private func applyCurrentGroupSort() {
        let sorted = groupPresentation.sortedGroupsForDisplay(duplicateGroups)
        duplicateGroups = sorted
        if let report = lastVisionReport {
            lastVisionReport = report.replacingDuplicateGroups(sorted)
        }
    }

    private func logScanReport(_ report: VisionScanReport) {
        let reductionE2E = String(format: "%.1f", report.endToEndReductionPercent)
        let extractionParallelGain = String(format: "%.2f", report.extractionParallelGain)
        let qualityParallelGain = String(format: "%.2f", report.qualityParallelGain)
        let elapsedSeconds = String(format: "%.1f", report.elapsedSeconds)
        let extractionSeconds = String(format: "%.1f", report.extractionSeconds)
        let comparisonSeconds = String(format: "%.1f", report.comparisonSeconds)
        let qualitySeconds = String(format: "%.1f", report.qualitySeconds)
        let overheadSeconds = String(format: "%.1f", report.overheadSeconds)
        let requestImageSeconds = String(format: "%.1f", report.requestImageSeconds)
        let featurePrintSeconds = String(format: "%.1f", report.featurePrintSeconds)
        let qualityRequestImageSeconds = String(format: "%.1f", report.qualityRequestImageSeconds)
        let qualityScoringSeconds = String(format: "%.1f", report.qualityScoringSeconds)

        logger.notice(
            "Scan complete. groups=\(report.duplicateGroups.count) elapsed=\(elapsedSeconds)s"
        )
        logger.debug(
            "Assets input=\(report.inputAssetCount) candidates=\(report.candidateAssetCount) processed=\(report.processedAssetCount) | pairsCompared=\(report.comparedPairCount) reduction=\(reductionE2E)%"
        )
        logger.debug(
            "Time total=\(elapsedSeconds)s extract=\(extractionSeconds)s compare=\(comparisonSeconds)s quality=\(qualitySeconds)s overhead=\(overheadSeconds)s"
        )
        logger.debug(
            "Extract work image=\(requestImageSeconds)s feature=\(featurePrintSeconds)s parallelGain=\(extractionParallelGain)x"
        )
        logger.debug(
            "Quality work image=\(qualityRequestImageSeconds)s score=\(qualityScoringSeconds)s parallelGain=\(qualityParallelGain)x"
        )
        logger.debugMemory("After scan complete")
    }

    @discardableResult
    private func loadCachedGroupsIfNeeded() async -> Bool {
        guard let snapshot = await cacheSession.loadSnapshotIfNeeded() else {
            return !duplicateGroups.isEmpty
        }

        let cachedGroups = groupPresentation.sortedGroupsForDisplay(snapshot.duplicateGroups)
        guard !cachedGroups.isEmpty else { return false }

        duplicateGroups = cachedGroups
        statusText = "Loaded previous scan results."
        logger.notice(
            "Loaded cached groups. groups=\(cachedGroups.count) threshold=\(snapshot.threshold)"
        )
        return true
    }

    private func persistCachedGroups(_ groups: [DuplicateGroup], threshold: Float) async {
        await cacheSession.persist(groups: groups, threshold: threshold)
    }

    private func applyPersistedMatchStrengthIfNeeded() {
        guard let value = matchStrengthStore.load() else { return }
        matchStrength = value
    }

    private func persistMatchStrength(_ value: Double) {
        matchStrengthStore.save(value)
    }

    func handleMemoryWarning() {
        logger.errorMemory(
            "Memory warning handled. isScanning=\(self.isScanning) groupsInMemory=\(self.duplicateGroups.count)"
        )
        guard self.isScanning else { return }
        self.duplicateGroups = self.groupPresentation.inScanPreviewGroups(from: self.duplicateGroups)
    }
}
