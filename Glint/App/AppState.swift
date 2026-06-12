//
//  AppState.swift
//  Glint
//
//  Top-level app coordinator: routes between onboarding, paywall and the
//  main experience, and owns the shared services.
//

import Combine
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    enum Route: Equatable {
        case onboarding
        case paywall
        case main
    }

    @Published var route: Route
    @Published var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.onboarding) }
    }

    let purchases: MockPurchaseService
    let analytics: AnalyticsService

    private enum Keys {
        static let onboarding = "glint.hasCompletedOnboarding"
    }

    init() {
        let purchases = MockPurchaseService()
        self.purchases = purchases
        // FirebaseAnalyticsService no-ops safely until Firebase is configured,
        // so it's preview/test-safe too.
        self.analytics = FirebaseAnalyticsService()

        let onboarded = UserDefaults.standard.bool(forKey: Keys.onboarding)
        self.hasCompletedOnboarding = onboarded

        if !onboarded {
            route = .onboarding
        } else if !purchases.isPremium {
            route = .paywall
        } else {
            route = .main
        }
    }

    func finishOnboarding() {
        hasCompletedOnboarding = true
        analytics.log("onboarding_completed")
        advanceFromGate()
    }

    /// Called after paywall purchase or dismissal to land on the main app.
    func enterMainApp() {
        withAnimation(.smooth(duration: 0.45)) { route = .main }
    }

    func showPaywall() {
        withAnimation(.smooth(duration: 0.4)) { route = .paywall }
    }

    private func advanceFromGate() {
        withAnimation(.smooth(duration: 0.45)) {
            route = purchases.isPremium ? .main : .paywall
        }
    }
}
