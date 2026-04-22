//
//  GlassHUDApp.swift
//  GlassHUD
//
//  Created by Adon Omeri on 22/4/2026.
//

import SwiftUI

@main
struct GlassHUDApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appDelegate.settings)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = HUDSettings()
    private let state = HUDState()
    private lazy var windowController = HUDWindowController(state: state)
    private lazy var eventReceiver = HUDEventReceiver(state: state)

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = windowController
        eventReceiver.start()
        settings.onToggle = { enabled in
            HUDWorkerController.shared.setReplacementEnabled(enabled)
        }
        HUDWorkerController.shared.launchIfNeeded()
        HUDWorkerController.shared.setReplacementEnabled(settings.hudReplacementEnabled)
    }
}
