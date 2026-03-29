//
//  AppRootView.swift
//  MediaCleaner
//
//  Created by Oleksandr Pylypenko on 27.03.2026.
//

import SwiftUI

/// Root view that launches the scanner feature from the app container.
struct AppRootView: View {
    let container: AppContainer

    var body: some View {
        ScannerComposer.makeScannerView(container: container)
    }
}

#Preview {
    AppRootView(container: AppContainerFactory.makeLive())
}
