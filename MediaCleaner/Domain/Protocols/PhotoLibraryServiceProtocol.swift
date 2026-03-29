//
//  PhotoLibraryServiceProtocol.swift
//  Vision
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import Photos

/// Describes the current photo library permission state.
enum PhotoLibraryAuthorizationState: String, Sendable {
    case authorized
    case limited
    case denied
    case restricted
    case notDetermined

    var canReadLibrary: Bool {
        self == .authorized || self == .limited
    }

    var title: String {
        switch self {
        case .authorized: return "Authorized"
        case .limited: return "Limited"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not Determined"
        }
    }
}

/// Chooses how selected photos should be deleted from the library.
enum PhotoDeletionMode: Sendable {
    case debugSimulation
    case executed
}

/// Result returned after requesting deletion of photo assets.
struct PhotoDeletionResult: Sendable {
    let requestedCount: Int
    let affectedCount: Int
    let mode: PhotoDeletionMode
}

@MainActor
/// Wraps PhotoKit operations needed by the scanner feature.
protocol PhotoLibraryServiceProtocol {
    func currentAuthorizationState() -> PhotoLibraryAuthorizationState
    func requestAuthorization() async -> PhotoLibraryAuthorizationState
    func fetchAllImageAssets() async -> [PHAsset]
    func fetchAssets(localIdentifiers: [String]) async -> [PHAsset]
    func deleteAssets(localIdentifiers: [String]) async throws -> PhotoDeletionResult
}
