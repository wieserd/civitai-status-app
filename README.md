# CivitaiStatus — macOS Background Menu Bar Monitor

A lightweight, native macOS Menu Bar application built in Swift and SwiftUI that runs silently in the background (`LSUIElement = true`), continuously monitors Civitai's operational health and GPU generator ecosystem, and presents live metrics in a native popover dashboard.

---

## ✨ Features

- **Menu Bar Resident:** Lives directly in your macOS top menu bar without cluttering the Dock or Cmd+Tab switcher (`LSUIElement = true`).
- **Dynamic Status Indicator:** Menu bar icon changes dynamically based on overall health:
  - 🟢 **Operational**
  - 🟡 **Degraded / GPU Issue**
  - 🔴 **Partial / Major Outage**
- **GPU Generator & Ecosystem Tracking:**
  - Continuously monitors active generation queues and cluster state across both **`civitai.red`** (staging/canary) and **`civitai.com`** (production).
  - Inspects live client-side React DOM via background headless WebKit for Mantine alert icons (`.mantine-Alert-icon`, `m_667f2a6a`), wrappers (`.mantine-Alert-wrapper`, `m_a5d60502`), and alert bodies (`.mantine-Alert-body`, `m_667c2793`).
  - Cross-validates cluster issues against the **Civitai Orchestration API** (`https://orchestration.civitai.com/v2/consumer/workflows`), detecting worker allocation failures (`No provider supports this job`).
  - Flags confirmed unavailable base models (**Illustrious**) as `🔴 Unavailable`.
  - Flags other models (**SDXL 1.0**, **Flux.1**, **Pony Diffusion**, **SD 1.5**) as `🟡 Degraded ?` with interactive uncertainty tooltips (`"We are not sure, but this model could be affected by the active GPU provider issue."`).
  - Automatically filters out legal disclaimers ("Image Generation Terms") so they never pollute notice banners.
- **Collapsible Dashboard Sections:**
  - **Generation Ecosystems:** Expandable/collapsible breakdown of individual base model cluster states.
  - **Core Infrastructure:** Expandable/collapsible status of all official Uptime Kuma monitors (Main Site, API, Job Subsystem, Image Delivery, File Delivery, Search).
- **Latency & Performance Gauge:**
  - Live round-trip response time (ms) with visual colored progress bar (<600ms green, 600–1500ms yellow, >1500ms red).
- **macOS Notifications:**
  - Dispatches native system notifications via `UNUserNotificationCenter` when ecosystem or infrastructure health degrades or recovers.
- **In-App Settings & Diagnostics:**
  - Configurable polling frequency (1 min, 5 min, 15 min, 30 min).
  - Secure API key and session cookie configuration.
  - Live real-time diagnostics log inspecting every probe cycle.
- **Automated Backup System:**
  - Rotating dual-backup system (`rotate_backup.sh`) keeping historical code snapshots in `.backups/`.

---

## 🚀 Building & Running

### Option 1: Standalone Build Script (Recommended)
Compile the release binary, package it into `CivitaiStatus.app`, and sign it:
```bash
./build_app.sh
open CivitaiStatus.app
```

### Option 2: Swift Package Manager
```bash
swift build -c release --disable-sandbox
```

### Option 3: Xcode
1. Open `CivitaiStatus.xcodeproj`.
2. Press **Cmd + R** to run.
3. Access the dashboard from the menu bar icon.

---

## 📁 Project Structure

```
CivitaiStatus/
├── CivitaiStatus.app/            # Compiled & signed macOS app bundle
├── CivitaiStatus.xcodeproj/      # Xcode project definition
├── Package.swift                 # SPM manifest
├── build_app.sh                  # Release compilation & packaging script
├── rotate_backup.sh              # Dual-slot backup rotation utility
├── .backups/                     # Rotated safety snapshots (backup_1, backup_2)
├── license.md                    # GNU General Public License v3.0
├── .gitignore                    # Build & environment ignore rules
├── CivitaiStatus/
│   ├── CivitaiStatusApp.swift    # Application entry point with MenuBarExtra
│   ├── Info.plist                # LSUIElement background agent definition
│   ├── CivitaiStatus.entitlements# App Sandbox client network permissions
│   ├── Models/
│   │   └── StatusModels.swift    # Health status, ecosystem models & uncertainty metadata
│   ├── Services/
│   │   ├── StatusMonitor.swift   # Async polling engine, API integration & health aggregation
│   │   ├── HeadlessPageChecker.swift # Headless WebKit DOM & React Mantine inspector
│   │   └── NotificationManager.swift # Native macOS push notification dispatcher
│   └── Views/
│       ├── DashboardView.swift   # Main popover interface with collapsible sections
│       ├── StatusBadgeView.swift # Status pill badge
│       └── ComponentRowView.swift# Infrastructure service row
└── readme.md
```

---

## 📜 License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [`license.md`](license.md) for full license details.
