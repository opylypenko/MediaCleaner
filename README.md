# MediaCleaner

MediaCleaner is an iOS app for scanning the user's photo library, finding visually similar or duplicate photos, and helping the user review which images to keep or remove.

The project is written in Swift with SwiftUI, PhotoKit, Vision, and Core Data. The current codebase focuses on one feature end to end: a scanner flow that requests photo-library access, indexes assets, analyzes similarity, shows duplicate groups, and supports review/deletion from a detail screen.

## Demo

- [Open demo video](docs/media/scanner-demo.mp4)

## Screenshots

<p align="center">
  <img src="docs/media/scanner-results.png" alt="Scanner results" width="48%" />
  <img src="docs/media/scanner-processing.png" alt="Scanner processing" width="48%" />
</p>

## What Is Implemented

- SwiftUI app shell with dependency composition and a single scanner-focused root flow.
- PhotoKit authorization, asset fetch, thumbnail loading, and asset deletion APIs.
- Core Data-backed indexing of photo metadata to support incremental rescans.
- Vision-based duplicate detection using feature prints.
- Metadata prefiltering and time-based slice splitting before expensive Vision work.
- Parallel extraction workers for image loading and feature-print generation.
- Post-group quality scoring to recommend which photo to keep in a duplicate group.
- Live scan progress, logging, diagnostics, and memory snapshots for long scans.
- Duplicate groups list, sorting, preview UI, and full-screen group detail review.
- Batch delete flow from the detail screen.
- Unit and contract tests for domain helpers, scanner presentation state, logging, persistence, and detector contracts.

## Scan Pipeline

The scanner currently works like this:

1. Request or validate Photo Library permission.
2. Fetch all image assets from the user's library.
3. Rebuild the metadata index in Core Data.
4. Pre-filter assets into coarse buckets using metadata such as aspect ratio and megapixel bucket.
5. Split large buckets into narrower time-window slices.
6. Extract Vision feature prints for slice candidates.
7. Compare feature prints and build duplicate groups.
8. Run quality scoring on grouped assets to recommend a keep candidate.
9. Present final groups in the UI and allow review/deletion.

## Architecture

The code is organized by feature and responsibility:

- `MediaCleaner/App`
  App entry point, composition root, container, logging.
- `MediaCleaner/Features/Scanner`
  Scanner UI, flow state, presentation models, detail screen.
- `MediaCleaner/Services/PhotoLibrary`
  PhotoKit authorization, fetch, delete, thumbnail loading.
- `MediaCleaner/Services/Indexing`
  Asset metadata indexing and incremental rescan support.
- `MediaCleaner/Services/Analysis`
  Vision duplicate detection pipeline, slice processing, grouping, quality scoring.
- `MediaCleaner/Data`
  Core Data persistence and scan cache storage.
- `MediaCleaner/Domain`
  Models, protocols, and pure helpers shared across the app.
- `MediaCleanerTests`
  Unit and contract tests.

## Key Technical Decisions

- The scanner feature uses a single flow-oriented view model rather than many small screen view models.
- `VisionDuplicateDetector` acts as an orchestrator; prefilter/report support and slice processing are split into helper modules for readability.
- Expensive image quality scoring is intentionally performed after grouping, not during early extraction, so the app scores only assets that actually end up in duplicate groups.

## Notes

- Current deployment target in the project file is iOS `26.2`.
- In `DEBUG` builds, photo deletion is simulated by `PhotoLibraryService` instead of physically removing assets.
- The app currently focuses on the scanner flow; there is no broader settings/onboarding/account feature set yet.
