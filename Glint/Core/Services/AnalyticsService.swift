//
//  AnalyticsService.swift
//  Glint
//
//  Protocol-fronted analytics. Phase 1 ships the console implementation;
//  Phase 2 swaps in a Firebase-backed conformer without touching call sites.
//

import Foundation

protocol AnalyticsService {
    func log(_ event: String, _ parameters: [String: Any])
}

extension AnalyticsService {
    func log(_ event: String) { log(event, [:]) }
}

/// Lightweight console logger used until Firebase is wired in Phase 2.
struct ConsoleAnalyticsService: AnalyticsService {
    func log(_ event: String, _ parameters: [String: Any]) {
        #if DEBUG
        let params = parameters.isEmpty ? "" : " \(parameters)"
        print("📊 [Analytics] \(event)\(params)")
        #endif
    }
}
