//
//  GlintApp.swift
//  Glint
//
//  App entry point. Owns the shared AppState (services + routing).
//  Phase 2 wires RevenueCat + Firebase initialization here.
//

import SwiftUI

@main
struct GlintApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
        }
    }
}
