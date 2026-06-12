//
//  FirebaseAnalyticsService.swift
//  Glint
//
//  Firebase-backed AnalyticsService. Mirrors events to the console in DEBUG
//  and no-ops safely when Firebase isn't configured (previews/tests).
//

import FirebaseAnalytics
import FirebaseCore
import Foundation

struct FirebaseAnalyticsService: AnalyticsService {
    func log(_ event: String, _ parameters: [String: Any]) {
        #if DEBUG
        let params = parameters.isEmpty ? "" : " \(parameters)"
        print("📊 [Analytics] \(event)\(params)")
        #endif

        guard FirebaseApp.app() != nil else { return }
        // Firebase accepts String and NSNumber parameter values only.
        let sanitized = parameters.compactMapValues { value -> Any? in
            switch value {
            case let s as String: return s
            case let n as NSNumber: return n
            case let b as Bool: return NSNumber(value: b)
            case let i as Int: return NSNumber(value: i)
            case let d as Double: return NSNumber(value: d)
            default: return String(describing: value)
            }
        }
        Analytics.logEvent(event, parameters: sanitized.isEmpty ? nil : sanitized)
    }
}
