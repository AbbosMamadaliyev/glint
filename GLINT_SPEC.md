# Glint — Technical Specification & Project Roadmap
### Deep Reference Document for Development

---

## Table of Contents

1. [Tech Stack](#tech-stack)
2. [App Architecture](#app-architecture)
3. [Detection Modules](#detection-modules)
4. [Screen & Feature List](#screen--feature-list)
5. [Monetization — RevenueCat](#monetization--revenuecat)
6. [Analytics & Infrastructure — Firebase](#analytics--infrastructure--firebase)
7. [Development Phases](#development-phases)

---

## Tech Stack

| Layer              | Technology                          | Purpose                                      |
|--------------------|-------------------------------------|----------------------------------------------|
| Language           | Swift 5.9+                          | All application code                         |
| UI Framework       | SwiftUI                             | All screens and components                   |
| Minimum iOS        | iOS 16.0                            | SwiftUI features, NavigationStack            |
| IR Detection       | AVFoundation + CoreImage + Metal    | Camera feed + pixel analysis                 |
| AI Detection       | Vision + CoreML + CreateML          | On-device lens shape recognition             |
| Magnetic Sensor    | CoreMotion (CMMagnetometer)         | Electromagnetic field reading                |
| Bluetooth          | CoreBluetooth                       | BLE device scanning                          |
| WiFi Scanning      | Network.framework + getifaddrs()    | Local subnet device discovery                |
| AR Overlay         | ARKit + RealityKit                  | Camera-space detection markers               |
| Monetization       | RevenueCat SDK                      | Subscriptions, entitlements, paywall         |
| Analytics          | Firebase Analytics                  | User behavior, funnel tracking               |
| Crash Reporting    | Firebase Crashlytics                | Crash logs and diagnostics                   |
| Remote Config      | Firebase Remote Config              | Paywall copy, pricing, feature flags         |
| A/B Testing        | Firebase A/B Testing                | Paywall variant testing                      |
| Dependency Mgmt    | Swift Package Manager (SPM)         | RevenueCat, Firebase packages                |

---

## App Architecture

```
Glint/
├── App/
│   ├── GlintApp.swift              # App entry point, RevenueCat + Firebase init
│   └── AppDelegate.swift
│
├── Core/
│   ├── Detection/
│   │   ├── IRDetectionEngine.swift       # AVFoundation + pixel analysis
│   │   ├── MagneticSensorEngine.swift    # CoreMotion magnetometer
│   │   ├── BluetoothScanEngine.swift     # CoreBluetooth BLE scanner
│   │   ├── WiFiScanEngine.swift          # Network.framework subnet scan
│   │   ├── AILensDetectionEngine.swift   # Vision + CoreML
│   │   └── AROverlayEngine.swift         # ARKit markers
│   │
│   ├── Models/
│   │   ├── DetectionResult.swift
│   │   ├── ScannedDevice.swift
│   │   └── ScanSession.swift
│   │
│   └── Services/
│       ├── PurchaseService.swift         # RevenueCat wrapper
│       ├── AnalyticsService.swift        # Firebase Analytics wrapper
│       └── RemoteConfigService.swift     # Firebase Remote Config wrapper
│
├── Features/
│   ├── Onboarding/
│   ├── Scanner/                          # Main IR + AI camera screen
│   ├── Results/                          # Scan results and alerts
│   ├── NetworkScan/                      # WiFi device list
│   ├── BluetoothScan/
│   ├── MagneticScan/
│   ├── Paywall/
│   └── Settings/
│
├── UI/
│   ├── Components/                       # Reusable SwiftUI components
│   ├── Theme/                            # Colors, fonts, spacing tokens
│   └── Modifiers/                        # Custom ViewModifiers
│
└── Resources/
    ├── GlintLensModel.mlmodel            # CoreML trained model
    └── Assets.xcassets
```

**Pattern:** MVVM + Combine for reactive state. Each detection engine is an `ObservableObject` emitting results via `@Published` properties.

---

## Detection Modules

### 1. IR Detection Engine

**How it works:** The iPhone camera sensor captures near-infrared light invisible to the naked eye. Camera lenses reflect IR in a characteristic bright circular pattern when a light source (flashlight) is present.

**Implementation:**
- `AVCaptureSession` with `AVCaptureVideoDataOutput` at 30fps
- Per-frame `CVPixelBuffer` → luminance channel extraction
- Threshold scan: pixels with brightness > 230/255 are flagged
- Cluster analysis: adjacent bright pixels grouped into candidate regions
- Shape filter: circularity score > 0.72, radius between 3–35px
- Temporal filter: candidate must persist for 8+ consecutive frames before alert
- Output: `IRDetectionResult` with confidence score, bounding rect, frame position

**False positive mitigation:**
- Size filter eliminates lamps and large reflections
- Circularity filter eliminates irregular surfaces (jewelry, metal)
- Temporal persistence eliminates momentary flashes
- User-adjustable sensitivity slider (conservative / balanced / aggressive)

---

### 2. AI Lens Detection Engine (CoreML)

**How it works:** A custom object detection model trained with CreateML recognizes the visual signature of camera lenses — regardless of whether IR light is present.

**Model training pipeline:**
- Dataset: 800–1200 labeled images of spy camera lenses (clock cameras, USB cameras, pinhole cameras, smoke detector cameras) + 600 negative samples (buttons, screws, holes, glass surfaces)
- Tool: CreateML Object Detector (Xcode)
- Output: `GlintLensModel.mlmodel` embedded in app bundle
- Target accuracy: precision > 85%, recall > 80%
- Model size target: under 15MB

**Runtime implementation:**
- `VNCoreMLModel` wrapping `GlintLensModel`
- `VNCoreMLRequest` executed on each camera frame via `VNImageRequestHandler`
- Results filtered by confidence > 0.70
- Bounding boxes drawn in SwiftUI overlay on camera feed

**Dataset sources:**
- Roboflow public datasets (spy camera detection)
- Manual photography of purchased spy camera units under varied lighting
- Data augmentation: rotation, brightness variation, blur

---

### 3. Magnetic Sensor Engine

**How it works:** Electronic devices emit electromagnetic fields. The iPhone's built-in magnetometer (CMMagnetometer) detects anomalies when held near hidden electronics.

**Implementation:**
- `CMMotionManager.startMagnetometerUpdates(to:)` at 30Hz
- Compute magnitude: `√(x² + y² + z²)` in microtesla (µT)
- Baseline calibration on start (device's ambient field)
- Alert threshold: deviation > 80µT from baseline
- Display: animated gauge showing live µT reading
- User instruction: sweep phone slowly across walls, furniture, and objects

---

### 4. Bluetooth Scanner Engine

**How it works:** Many spy cameras use Bluetooth Low Energy for remote access or configuration. The scanner lists nearby BLE devices with signal strength and device metadata.

**Implementation:**
- `CBCentralManager` with `scanForPeripherals(withServices: nil)`
- Collects: device name, UUID, RSSI signal strength, manufacturer data
- Suspicious flag logic: unnamed devices with strong RSSI (> -60dBm), known spy camera manufacturer UUIDs, devices advertising camera-related service UUIDs
- Results displayed as sorted device list with signal strength bars

**Permissions required:** `NSBluetoothAlwaysUsageDescription`

---

### 5. WiFi Network Scanner Engine

**How it works:** Devices on the same WiFi network, including hidden cameras that stream over IP, appear as network nodes. The scanner discovers all devices on the subnet.

**Implementation:**
- `getifaddrs()` to determine current subnet (e.g., 192.168.1.0/24)
- Concurrent `NWConnection` TCP probes to all 254 addresses on port 80, 554 (RTSP), 8080
- Responders collected as active devices
- mDNS/Bonjour via `NetServiceBrowser` for device name resolution
- Device flagging: open RTSP port (554) = likely IP camera, unknown device name = suspicious
- Results: list of discovered devices with IP, hostname (if resolved), open ports, suspicious flag

**Note:** Raw socket access is not available on iOS. Port-probe approach is the standard method used by all App Store-compliant network scanner apps.

---

### 6. AR Overlay Engine

**How it works:** When a suspicious object is detected, ARKit places a visual 3D marker anchored to the object's position in real space, persisting as the user moves the phone.

**Implementation:**
- `ARWorldTrackingConfiguration` for full 6DOF tracking
- On IR or AI detection hit: create `ARAnchor` at detection position
- `RealityKit` entity with custom material (animated ring + warning label)
- Anchor persists for the scan session duration
- User can tap a marker to dismiss or flag as false positive

**Requires:** iPhone with A12 chip or later (iOS 16 minimum satisfies this)

---

## Screen & Feature List

### Onboarding (first launch only)
- Screen 1: Value proposition — "Find hidden cameras in 60 seconds"
- Screen 2: How it works — 3-step visual (IR / Network / AI)
- Screen 3: Privacy promise — "Everything runs on your device. Nothing leaves your phone."
- Screen 4: Permissions request — Camera, Bluetooth, Local Network, Motion
- Screen 5: Paywall (hard paywall, no free trial at launch)

### Home / Dashboard
- Active scan mode selector: IR Camera / Magnetic / Bluetooth / WiFi / AI
- Last scan summary card
- Quick scan button (runs IR + Bluetooth simultaneously)
- Tips card: "How to sweep a hotel room"

### IR + AI Scanner Screen (main screen)
- Full-screen live camera feed
- Detection overlay: bounding boxes on candidates, confidence percentage
- AR markers on confirmed hits
- Bottom HUD: sensitivity slider, flashlight toggle, alert count
- Alert modal when detection confidence exceeds threshold

### Magnetic Scanner Screen
- Animated gauge (0–300µT range)
- Current reading + baseline delta
- Alert zone indicator
- Instruction overlay: "Move slowly across walls and furniture"

### Bluetooth Scanner Screen
- Scanning animation on start
- Device list: name, signal strength bar, distance estimate, suspicious badge
- Detail sheet per device: UUID, manufacturer data, flagging reason

### WiFi Network Scanner Screen
- Requires WiFi connection — shows error state if on cellular
- Scanning progress (0/254 → live count)
- Device list: IP address, hostname, open ports, device type icon
- Suspicious badge for cameras (RTSP port, unknown device)
- Detail sheet per device

### Scan Results Screen
- Summary: X suspicious items found, Y devices on network, Z BLE devices
- Item-by-item breakdown with photos (user can snapshot detections)
- Share report option (PDF summary of scan session)
- "Scan again" CTA

### Paywall Screen
- Headline driven by Remote Config (A/B testable)
- Three plan cards: Monthly / Yearly (highlighted) / Lifetime
- Feature checklist below plans
- Restore purchases button
- Privacy Policy + Terms links
- Dismiss option (X) — shown after 2 seconds

### Settings Screen
- Subscription status and management
- Detection sensitivity presets
- Notification preferences
- Scan history (last 10 sessions)
- About / version info
- Rate the app CTA
- Contact support

---

## Monetization — RevenueCat

### Configuration

```swift
// GlintApp.swift
Purchases.configure(withAPIKey: "appl_xxxxxxxxxxxx")
Purchases.logLevel = .debug // remove for production
```

### Products (configure in App Store Connect)

| Identifier                        | Type         | Price  |
|-----------------------------------|--------------|--------|
| `com.glint.monthly`               | Auto-renewing subscription | $5.99/mo |
| `com.glint.yearly`                | Auto-renewing subscription | $39.99/yr |
| `com.glint.lifetime`              | Non-consumable IAP | $59.99 |

### Entitlement

- Entitlement ID: `glint_premium`
- All three products grant this entitlement
- Check at app launch and before showing any locked feature

```swift
// PurchaseService.swift
func checkEntitlement() async -> Bool {
    let customerInfo = try? await Purchases.shared.customerInfo()
    return customerInfo?.entitlements["glint_premium"]?.isActive == true
}
```

### Paywall logic

- Onboarding ends → PaywallView presented (cannot be dismissed for first 2 seconds)
- Any locked feature tapped → PaywallView presented as sheet
- RevenueCat Paywall SDK used for easy A/B testing of paywall designs

### RevenueCat Events to track

- `paywall_presented` — which trigger point
- `paywall_dismissed` — without purchase
- `purchase_started` — which plan
- `purchase_completed` — conversion
- `trial_started` (if free trial added later)
- `subscription_cancelled`

---

## Analytics & Infrastructure — Firebase

### Firebase Products Used

| Product              | Purpose                                                       |
|----------------------|---------------------------------------------------------------|
| Firebase Analytics   | User behavior, screen views, funnel analysis                  |
| Firebase Crashlytics | Crash and ANR reporting with stack traces                     |
| Firebase Remote Config | Paywall headline, pricing display, feature flags            |
| Firebase A/B Testing | Paywall headline variants, plan highlight variants            |

### Key Analytics Events

```swift
// AnalyticsService.swift — custom events
Analytics.logEvent("scan_started", parameters: ["mode": "ir"])
Analytics.logEvent("detection_triggered", parameters: ["confidence": 0.87, "mode": "ai"])
Analytics.logEvent("false_positive_reported", parameters: ["mode": "ir"])
Analytics.logEvent("scan_completed", parameters: ["duration": 45, "alerts": 2])
Analytics.logEvent("paywall_viewed", parameters: ["trigger": "scan_result"])
Analytics.logEvent("network_scan_completed", parameters: ["devices_found": 8])
```

### Remote Config Keys

| Key                        | Default value                        | Purpose                     |
|----------------------------|--------------------------------------|-----------------------------|
| `paywall_headline`         | "Stay private wherever you go"       | A/B test paywall headline   |
| `paywall_highlighted_plan` | `yearly`                             | Which plan card is featured |
| `ir_sensitivity_default`   | `0.72`                               | Default detection threshold |
| `onboarding_steps`         | `5`                                  | Enable/disable onboarding screens |
| `show_lifetime_plan`       | `true`                               | Toggle lifetime plan visibility |

### Firebase Setup Notes

- Use SPM to add Firebase packages: `firebase-ios-sdk`
- Add `GoogleService-Info.plist` to project
- Initialize in `AppDelegate.swift` with `FirebaseApp.configure()`
- Crashlytics: enable "Upload Symbol" run script phase in Xcode build settings

---

## Development Phases

---

### Phase 1 — Foundation & MVP (Weeks 1–5)
**Goal:** Working app on TestFlight with IR scanning and paywall. Submittable to App Store.

**Tasks:**
- [ ] Xcode project setup with SwiftUI, SPM, folder structure
- [ ] RevenueCat SDK integration + App Store Connect product configuration
- [ ] Firebase SDK integration (Analytics + Crashlytics)
- [ ] App theme: color tokens, typography, spacing system
- [ ] App icon design (final) + launch screen
- [ ] Onboarding flow (5 screens) with permission requests
- [ ] Hard paywall screen with 3 plans, RevenueCat purchase flow
- [ ] IR Detection Engine (AVFoundation + pixel analysis + temporal filter)
- [ ] Main Scanner screen: live camera feed + detection overlay
- [ ] Magnetic Scanner screen: gauge + live reading
- [ ] Basic Settings screen: subscription status, sensitivity
- [ ] Privacy manifest (`PrivacyInfo.xcprivacy`) — required since iOS 17.2+
- [ ] App Store Connect setup: metadata, screenshots (6.7", 5.5"), privacy labels
- [ ] TestFlight internal build

**Phase 1 deliverable:** App Store submission — IR scan + Magnetic scan + Paywall working.

---

### Phase 2 — Full Detection Suite (Weeks 6–10)
**Goal:** All 5 detection modules live. AI model trained and integrated.

**Tasks:**
- [ ] Bluetooth Scanner Engine + UI screen
- [ ] WiFi Network Scanner Engine + UI screen
- [ ] CoreML model dataset collection (800+ images) via Roboflow or manual
- [ ] CreateML model training — target precision >85%
- [ ] AI Lens Detection Engine integration (Vision + CoreML)
- [ ] ARKit overlay engine — markers on detection hits
- [ ] Scan Results screen with session summary and snapshot feature
- [ ] Home dashboard screen with quick scan + last session card
- [ ] Detection history: last 10 scan sessions stored locally (UserDefaults / SwiftData)
- [ ] Scan session PDF report generation (PDFKit)
- [ ] Alert UX polish: haptics (CoreHaptics), sound feedback
- [ ] Update App Store screenshots to include new screens
- [ ] App Store update submission

**Phase 2 deliverable:** Full feature set live on App Store. All 5 detection modules working.

---

### Phase 3 — Optimization & Growth (Weeks 11–15)
**Goal:** Improve conversion rate, reduce churn, prepare for marketing push.

**Tasks:**
- [ ] Firebase Remote Config integration — paywall headline and plan highlight configurable
- [ ] Firebase A/B Testing: test 2 paywall headlines, measure conversion
- [ ] RevenueCat Paywall SDK — use pre-built paywall UI for faster iteration
- [ ] Sensitivity calibration: test against real spy cameras, adjust IR thresholds
- [ ] False positive reduction: refine temporal filter, add user "report false positive" flow
- [ ] Onboarding A/B test: 3-step vs 5-step, measure paywall reach rate
- [ ] "How to sweep a room" in-app guide with animated steps
- [ ] App rating prompt (SKStoreReviewRequest) — triggered after successful scan
- [ ] ASO keyword research and metadata optimization
- [ ] App Store preview video (15–30s) — screen recording of IR detection in action
- [ ] Localization prep: extract all strings to Localizable.strings
- [ ] iPad layout support (secondary, split view)
- [ ] Performance audit: memory usage during camera session, battery draw

**Phase 3 deliverable:** Conversion-optimized paywall, A/B tested. Ready for paid UA and organic push.

---

### Phase 4 — Scale & Expansion (Weeks 16+)
**Goal:** Expand reach, add power-user features, explore new markets.

**Tasks:**
- [ ] Full localization: EN, DE, FR, ES, JA, KO (top App Store markets)
- [ ] Home Screen Widget (WidgetKit): "Quick Scan" shortcut
- [ ] Siri Shortcut: "Hey Siri, scan the room with Glint"
- [ ] Apple Watch companion: show magnetic sensor reading on wrist
- [ ] iCloud sync for scan history across devices
- [ ] Improved AI model v2: retrain with larger dataset (2000+ images), add more camera types
- [ ] Advanced network scan: ARP-based with Network Extension entitlement (requires Apple approval)
- [ ] Referral / share flow: "Share Glint with a travel friend"
- [ ] Affiliate / partnership exploration: travel blogs, privacy newsletters
- [ ] Android version evaluation (separate project)

---

## Privacy & App Store Compliance Notes

- **Camera usage:** `NSCameraUsageDescription` — required, justify for IR scanning
- **Bluetooth:** `NSBluetoothAlwaysUsageDescription` — required
- **Local Network:** `NSLocalNetworkUsageDescription` — required for WiFi scan, must justify in App Store review notes
- **Motion:** `NSMotionUsageDescription` — required for magnetometer
- **Privacy manifest:** All third-party SDKs (Firebase, RevenueCat) must be declared in `PrivacyInfo.xcprivacy`
- **Data collection:** Glint collects no personal data and performs all detection on-device. Declare "No data collected" for most categories in App Store privacy labels. RevenueCat collects purchase data — declare accordingly.
- **App Store guideline risk:** Apps claiming to detect cameras must not make guarantees of 100% detection. Paywall must show price clearly before purchase. Local network permission requires clear user-facing justification in both the permission string and App Store review notes.
