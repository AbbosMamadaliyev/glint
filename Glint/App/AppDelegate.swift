//
//  AppDelegate.swift
//  Glint
//
//  Boots Firebase (Analytics + Crashlytics) at launch. Wired into the SwiftUI
//  lifecycle via UIApplicationDelegateAdaptor in GlintApp.
//

import FirebaseCore
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Configure only when the GoogleService-Info.plist is present, so
        // SwiftUI previews and unit tests don't trip over a missing config.
        if FirebaseApp.app() == nil,
           Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            FirebaseApp.configure()
        }
        return true
    }
}
