//
//  MediaCleanerApp.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import SwiftUI

@main
@MainActor
/// App entry point that boots the container and renders the root screen.
struct MediaCleanerApp: App {
    private let container = AppContainerFactory.makeLive()

    init() {
        container.logger.app.notice("App launched")
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(container: container)
        }
    }
}
