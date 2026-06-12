//
//  RootView.swift
//  Glint
//
//  Top-level router. Cross-fades between onboarding, the hard paywall, and
//  the main experience based on AppState.route.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        ZStack {
            GlintColor.background.ignoresSafeArea()

            switch app.route {
            case .onboarding:
                OnboardingView()
                    .transition(.opacity)
            case .paywall:
                PaywallView(asGate: true)
                    .transition(.opacity)
            case .main:
                HomeView()
                    .transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.colorScheme, .dark)
    }
}

#Preview {
    RootView().environmentObject(AppState())
}
