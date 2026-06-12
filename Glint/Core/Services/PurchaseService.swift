//
//  PurchaseService.swift
//  Glint
//
//  Protocol-fronted purchasing so the UI never depends on RevenueCat directly.
//  Phase 1 ships a mock that simulates a purchase flow; Phase 2 drops in a
//  RevenueCat-backed conformer behind the same interface.
//

import Combine
import Foundation

struct GlintPlan: Identifiable, Equatable {
    enum Period { case monthly, yearly, lifetime }

    let id: String
    let period: Period
    let title: String
    let price: String
    /// Secondary line, e.g. per-week equivalent or "billed yearly".
    let caption: String
    /// Optional ribbon, e.g. "BEST VALUE".
    let badge: String?

    static let monthly = GlintPlan(
        id: "com.glint.monthly", period: .monthly,
        title: "Monthly", price: "$5.99", caption: "Billed every month", badge: nil
    )
    static let yearly = GlintPlan(
        id: "com.glint.yearly", period: .yearly,
        title: "Yearly", price: "$39.99", caption: "Just $3.33 / month", badge: "BEST VALUE"
    )
    static let lifetime = GlintPlan(
        id: "com.glint.lifetime", period: .lifetime,
        title: "Lifetime", price: "$59.99", caption: "One-time payment", badge: nil
    )

    static let all: [GlintPlan] = [.yearly, .monthly, .lifetime]
}

@MainActor
protocol PurchaseService: AnyObject {
    var isPremium: Bool { get }
    func purchase(_ plan: GlintPlan) async throws
    func restore() async throws
}

enum PurchaseError: LocalizedError {
    case cancelled
    case failed

    var errorDescription: String? {
        switch self {
        case .cancelled: return "Purchase cancelled."
        case .failed: return "Something went wrong. Please try again."
        }
    }
}

/// Mock purchase service. Persists entitlement in UserDefaults so the paywall
/// state survives relaunch during development.
@MainActor
final class MockPurchaseService: PurchaseService, ObservableObject {
    @Published private(set) var isPremium: Bool {
        didSet { UserDefaults.standard.set(isPremium, forKey: Self.key) }
    }

    private static let key = "glint.isPremium"

    init() {
        isPremium = UserDefaults.standard.bool(forKey: Self.key)
    }

    func purchase(_ plan: GlintPlan) async throws {
        // Simulate StoreKit round-trip latency.
        try? await Task.sleep(nanoseconds: 1_400_000_000)
        isPremium = true
    }

    func restore() async throws {
        try? await Task.sleep(nanoseconds: 800_000_000)
        // In the mock nothing to restore unless previously purchased.
        if !isPremium { throw PurchaseError.failed }
    }

    /// Dev affordance — wipe entitlement to re-test the funnel.
    func resetForTesting() { isPremium = false }
}
