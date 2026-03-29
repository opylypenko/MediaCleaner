//
//  VisionFeaturePrintExtractor.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 28.03.2026.
//

import Foundation
import Photos
import UIKit
import Vision

/// Extracted Vision feature print for a single asset.
struct VisionFeaturePrintExtraction: @unchecked Sendable {
    let observation: VNFeaturePrintObservation
    let timings: VisionFeaturePrintExtractionTimings
}

/// Per-asset timing breakdown for the feature-print extraction path.
struct VisionFeaturePrintExtractionTimings: Sendable {
    let requestImageSeconds: Double
    let featurePrintSeconds: Double
}

/// Quality-scoring result for a single grouped asset.
struct VisionAssetQualityAssessment: Sendable {
    let score: Float
    let timings: VisionAssetQualityAssessmentTimings
}

/// Per-asset timing breakdown for the post-group quality path.
struct VisionAssetQualityAssessmentTimings: Sendable {
    let requestImageSeconds: Double
    let scoringSeconds: Double
}

/// Outcome of a single quality-scoring attempt.
struct VisionAssetQualityAttempt: Sendable {
    let assessment: VisionAssetQualityAssessment?
    let timings: VisionAssetQualityAssessmentTimings
}

/// Outcome of a single extraction attempt, including failure classification.
struct VisionFeaturePrintAttempt: @unchecked Sendable {
    let extraction: VisionFeaturePrintExtraction?
    let failure: VisionFeaturePrintExtractionFailure?
    let timings: VisionFeaturePrintExtractionTimings
}

/// Failure reasons surfaced by feature-print extraction diagnostics.
enum VisionFeaturePrintExtractionFailure: String, Sendable {
    case noImage
    case noCGImage
    case featurePrintRequestFailed
    case missingObservation
}

/// Loads images and produces Vision feature prints for candidate assets.
enum VisionFeaturePrintExtractor {
    private static let imageRequestTimeoutSeconds: TimeInterval = 8

    static func extract(from asset: PHAsset) async -> VisionFeaturePrintExtraction? {
        await extractAttempt(from: asset).extraction
    }

    static func extractAttempt(from asset: PHAsset) async -> VisionFeaturePrintAttempt {
        let imageRequestStartedAt = Date()
        guard let image = await requestImage(for: asset) else {
            return VisionFeaturePrintAttempt(
                extraction: nil,
                failure: .noImage,
                timings: VisionFeaturePrintExtractionTimings(
                    requestImageSeconds: Date().timeIntervalSince(imageRequestStartedAt),
                    featurePrintSeconds: 0
                )
            )
        }
        let requestImageSeconds = Date().timeIntervalSince(imageRequestStartedAt)

        return autoreleasepool {
            guard let cgImage = image.cgImage else {
                return VisionFeaturePrintAttempt(
                    extraction: nil,
                    failure: .noCGImage,
                    timings: VisionFeaturePrintExtractionTimings(
                        requestImageSeconds: requestImageSeconds,
                        featurePrintSeconds: 0
                    )
                )
            }

            let request = VNGenerateImageFeaturePrintRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            let featurePrintStartedAt = Date()

            do {
                try handler.perform([request])
                let featurePrintSeconds = Date().timeIntervalSince(featurePrintStartedAt)
                guard let observation = request.results?.first as? VNFeaturePrintObservation else {
                    return VisionFeaturePrintAttempt(
                        extraction: nil,
                        failure: .missingObservation,
                        timings: VisionFeaturePrintExtractionTimings(
                            requestImageSeconds: requestImageSeconds,
                            featurePrintSeconds: featurePrintSeconds
                        )
                    )
                }

                return VisionFeaturePrintAttempt(
                    extraction: VisionFeaturePrintExtraction(
                        observation: observation,
                        timings: VisionFeaturePrintExtractionTimings(
                            requestImageSeconds: requestImageSeconds,
                            featurePrintSeconds: featurePrintSeconds
                        )
                    ),
                    failure: nil,
                    timings: VisionFeaturePrintExtractionTimings(
                        requestImageSeconds: requestImageSeconds,
                        featurePrintSeconds: featurePrintSeconds
                    )
                )
            } catch {
                return VisionFeaturePrintAttempt(
                    extraction: nil,
                    failure: .featurePrintRequestFailed,
                    timings: VisionFeaturePrintExtractionTimings(
                        requestImageSeconds: requestImageSeconds,
                        featurePrintSeconds: Date().timeIntervalSince(featurePrintStartedAt)
                    )
                )
            }
        }
    }

    static func scoreQuality(
        for asset: PHAsset,
        qualityAnalysisDimension: Int
    ) async -> VisionAssetQualityAttempt {
        let imageRequestStartedAt = Date()
        guard let image = await requestImage(for: asset) else {
            return VisionAssetQualityAttempt(
                assessment: nil,
                timings: VisionAssetQualityAssessmentTimings(
                    requestImageSeconds: Date().timeIntervalSince(imageRequestStartedAt),
                    scoringSeconds: 0
                )
            )
        }

        let requestImageSeconds = Date().timeIntervalSince(imageRequestStartedAt)
        let scoringStartedAt = Date()
        let score = VisionImageQualityScorer.score(
            for: asset,
            image: image,
            qualityAnalysisDimension: qualityAnalysisDimension
        )
        let scoringSeconds = Date().timeIntervalSince(scoringStartedAt)

        return VisionAssetQualityAttempt(
            assessment: VisionAssetQualityAssessment(
                score: score,
                timings: VisionAssetQualityAssessmentTimings(
                    requestImageSeconds: requestImageSeconds,
                    scoringSeconds: scoringSeconds
                )
            ),
            timings: VisionAssetQualityAssessmentTimings(
                requestImageSeconds: requestImageSeconds,
                scoringSeconds: scoringSeconds
            )
        )
    }

    static func distance(
        between lhs: VNFeaturePrintObservation,
        and rhs: VNFeaturePrintObservation
    ) -> Float? {
        var result: Float = .greatestFiniteMagnitude

        do {
            try lhs.computeDistance(&result, to: rhs)
            return result
        } catch {
            return nil
        }
    }

    private static func requestImage(for asset: PHAsset) async -> UIImage? {
        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isSynchronous = false
        options.isNetworkAccessAllowed = true

        // Keep full image framing for feature extraction. `aspectFill` can crop
        // important regions differently across near-identical shots.
        let targetSize = CGSize(width: 256, height: 256)

        return await withCheckedContinuation { continuation in
            let lock = NSLock()
            var hasResumed = false
            var degradedFallbackImage: UIImage?
            var requestID: PHImageRequestID = PHInvalidImageRequestID

            func resumeIfNeeded(with image: UIImage?, cancelRequest: Bool = false) {
                var activeRequestID = PHInvalidImageRequestID
                var shouldResume = false

                lock.lock()
                if !hasResumed {
                    hasResumed = true
                    activeRequestID = requestID
                    shouldResume = true
                }
                lock.unlock()

                guard shouldResume else { return }
                if cancelRequest, activeRequestID != PHInvalidImageRequestID {
                    manager.cancelImageRequest(activeRequestID)
                }
                continuation.resume(returning: image)
            }

            requestID = manager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                let isCancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                let hasError = info?[PHImageErrorKey] != nil
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false

                if isDegraded {
                    lock.lock()
                    degradedFallbackImage = image ?? degradedFallbackImage
                    let alreadyResumed = hasResumed
                    lock.unlock()
                    if alreadyResumed { return }
                    return
                }

                lock.lock()
                let fallbackImage = degradedFallbackImage
                let alreadyResumed = hasResumed
                lock.unlock()

                if alreadyResumed { return }

                if isCancelled || hasError {
                    resumeIfNeeded(with: fallbackImage)
                    return
                }

                resumeIfNeeded(with: image ?? fallbackImage)
            }

            DispatchQueue.global(qos: .utility).asyncAfter(
                deadline: .now() + imageRequestTimeoutSeconds
            ) {
                lock.lock()
                let fallbackImage = degradedFallbackImage
                let alreadyResumed = hasResumed
                lock.unlock()

                if alreadyResumed { return }
                resumeIfNeeded(with: fallbackImage, cancelRequest: true)
            }
        }
    }
}

/// Scores extracted images so the best asset can be kept in a duplicate group.
private enum VisionImageQualityScorer {
    static func score(
        for asset: PHAsset,
        image: UIImage,
        qualityAnalysisDimension: Int
    ) -> Float {
        let resolutionScore = normalizedResolutionScore(for: asset)
        let imageMetrics = analyzeImageQualityMetrics(
            image.cgImage,
            qualityAnalysisDimension: qualityAnalysisDimension
        )
        let sharpnessScore = imageMetrics?.sharpness ?? 0.5
        let exposureScore = imageMetrics?.exposureBalance ?? 0.5

        var score: Float =
            (0.44 * resolutionScore)
            + (0.34 * sharpnessScore)
            + (0.22 * exposureScore)

        if asset.isFavorite {
            score += 0.08
        }

        if asset.mediaSubtypes.contains(.photoScreenshot) {
            score -= 0.25
        }

        if asset.mediaSubtypes.contains(.photoPanorama) {
            score -= 0.05
        }

        score += 0.06 * recencyScore(for: asset.creationDate)
        return clamped(score, min: 0, max: 1)
    }

    private static func normalizedResolutionScore(for asset: PHAsset) -> Float {
        let pixelCount = max(asset.pixelWidth * asset.pixelHeight, 1)
        let megaPixels = Double(pixelCount) / 1_000_000
        let normalized = log1p(megaPixels) / log1p(24)
        return clamped(Float(normalized), min: 0, max: 1)
    }

    private static func recencyScore(for creationDate: Date?) -> Float {
        guard let creationDate else { return 0.5 }
        let ageSeconds = max(Date().timeIntervalSince(creationDate), 0)
        let ageYears = ageSeconds / (365 * 24 * 60 * 60)
        let normalized = 1 - min(max(ageYears / 5, 0), 1)
        return Float(normalized)
    }

    private static func analyzeImageQualityMetrics(
        _ cgImage: CGImage?,
        qualityAnalysisDimension: Int
    ) -> (sharpness: Float, exposureBalance: Float)? {
        guard let cgImage else { return nil }

        let width = qualityAnalysisDimension
        let height = qualityAnalysisDimension
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: width * height * bytesPerPixel)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.interpolationQuality = .medium
        context.draw(
            cgImage,
            in: CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height))
        )

        var luma = [Float](repeating: 0, count: width * height)
        var lumaSum: Float = 0
        var clippedShadows = 0
        var clippedHighlights = 0

        for index in 0..<(width * height) {
            let pixelOffset = index * bytesPerPixel
            let r = Float(pixels[pixelOffset]) / 255
            let g = Float(pixels[pixelOffset + 1]) / 255
            let b = Float(pixels[pixelOffset + 2]) / 255
            let value = (0.2126 * r) + (0.7152 * g) + (0.0722 * b)

            luma[index] = value
            lumaSum += value

            if value <= 0.04 { clippedShadows += 1 }
            if value >= 0.98 { clippedHighlights += 1 }
        }

        let totalPixels = Float(width * height)
        let meanLuma = lumaSum / totalPixels
        let highlightRatio = Float(clippedHighlights) / totalPixels
        let shadowRatio = Float(clippedShadows) / totalPixels

        var gradientEnergy: Float = 0
        var gradientSamples: Float = 0

        for y in 0..<(height - 1) {
            for x in 0..<(width - 1) {
                let index = (y * width) + x
                let dx = abs(luma[index] - luma[index + 1])
                let dy = abs(luma[index] - luma[index + width])
                gradientEnergy += dx + dy
                gradientSamples += 2
            }
        }

        let normalizedSharpness = clamped(
            (gradientEnergy / max(gradientSamples, 1.0)) / 0.12,
            min: 0,
            max: 1
        )
        let clippingPenalty = clamped((highlightRatio + shadowRatio) * 2.2, min: 0, max: 1)
        let midtoneBalance = 1 - clamped(abs(meanLuma - 0.5) / 0.35, min: 0, max: 1)
        let exposure = clamped(
            (0.6 * midtoneBalance) + (0.4 * (1 - clippingPenalty)),
            min: 0,
            max: 1
        )

        return (sharpness: normalizedSharpness, exposureBalance: exposure)
    }

    private static func clamped(_ value: Float, min lower: Float, max upper: Float) -> Float {
        Swift.min(Swift.max(value, lower), upper)
    }
}
