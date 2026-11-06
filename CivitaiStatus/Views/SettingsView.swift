import SwiftUI

public struct SettingsView: View {
    @ObservedObject var monitor: StatusMonitor
    @ObservedObject private var loginManager = LaunchAtLoginManager.shared

    var onBack: (() -> Void)?

    @State private var selectedTab: SettingsTab = .general
    @State private var showApiKey = false
    @State private var showCookie = false
    @State private var testResult: String?
    @State private var isTesting = false

    public enum SettingsTab: String, CaseIterable, Identifiable {
        case general = "General"
        case api = "API & Cluster"
        case diagnostics = "Diagnostics"
        case about = "About"

        public var id: String { rawValue }

        public var icon: String {
            switch self {
            case .general: return "gearshape.fill"
            case .api: return "key.fill"
            case .diagnostics: return "terminal.fill"
            case .about: return "info.circle.fill"
            }
        }
    }

    private let intervals: [(Double, String)] = [
        (60, "1 Minute"),
        (300, "5 Minutes (Default)"),
        (900, "15 Minutes"),
        (1800, "30 Minutes"),
        (3600, "1 Hour"),
        (7200, "2 Hours"),
        (14400, "4 Hours"),
        (28800, "8 Hours"),
        (86400, "24 Hours")
    ]

    public init(monitor: StatusMonitor, onBack: (() -> Void)? = nil) {
        self.monitor = monitor
        self.onBack = onBack
    }

    public var body: some View {
        VStack(spacing: 12) {
            // Header Bar
            HStack(spacing: 8) {
                if let onBack = onBack {
                    Button(action: onBack) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .bold))
                            Text("Dashboard")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(.accentColor)
                    }
                    .buttonStyle(.plain)
                }

                Text("Settings")
                    .font(.system(size: 15, weight: .bold))

                Spacer()

                if onBack != nil {
                    Button(action: {
                        SettingsWindowManager.shared.openSettings(monitor: monitor)
                    }) {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Open in Separate Window")
                }
            }

            // Custom Segmented Pill Tab Bar
            HStack(spacing: 4) {
                ForEach(SettingsTab.allCases) { tab in
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedTab = tab
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 10))
                            Text(tab.rawValue)
                                .font(.system(size: 10, weight: selectedTab == tab ? .bold : .medium))
                        }
                        .padding(.vertical, 5)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(selectedTab == tab ? Color.accentColor.opacity(0.18) : Color.clear)
                        )
                        .foregroundColor(selectedTab == tab ? .accentColor : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))

            // Content Cards
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    switch selectedTab {
                    case .general:
                        generalContent
                    case .api:
                        apiContent
                    case .diagnostics:
                        diagnosticsContent
                    case .about:
                        aboutContent
                    }
                }
                .padding(.vertical, 2)
            }
            .frame(maxHeight: 340)

            Divider()

            // Footer
            HStack {
                Text("CivitaiStatus v1.0")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)

                Spacer()

                Button("Done") {
                    if let onBack = onBack {
                        onBack()
                    } else {
                        NSApp.keyWindow?.close()
                    }
                }
                .font(.system(size: 11))
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 340)
    }

    // MARK: - General Tab
    private var generalContent: some View {
        VStack(spacing: 8) {
            // Startup Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "power")
                        .foregroundColor(.blue)
                        .font(.system(size: 12))
                    Text("STARTUP")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                }

                Toggle(isOn: Binding(
                    get: { loginManager.isEnabled },
                    set: { loginManager.setEnabled($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Launch at Login")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Start CivitaiStatus automatically on login")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.06), lineWidth: 1))
            )

            // Update Frequency Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "timer")
                        .foregroundColor(.orange)
                        .font(.system(size: 12))
                    Text("AUTO-REFRESH INTERVAL")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                }

                HStack {
                    Text("Check every:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Picker("", selection: Binding(
                        get: { monitor.checkInterval },
                        set: { monitor.updateInterval($0) }
                    )) {
                        ForEach(intervals, id: \.0) { item in
                            Text(item.1).tag(item.0)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }

                Text("Controls how often background probes check Civitai and GPU cluster state.")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.06), lineWidth: 1))
            )

            // Notifications Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "bell.badge.fill")
                        .foregroundColor(.purple)
                        .font(.system(size: 12))
                    Text("NOTIFICATIONS")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                }

                Toggle(isOn: $monitor.notificationsEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("System Alerts")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Send macOS banner notifications when outages happen")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.06), lineWidth: 1))
            )
        }
    }

    // MARK: - API Tab
    private var apiContent: some View {
        VStack(spacing: 8) {
            // API Key Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "key.fill")
                        .foregroundColor(.green)
                        .font(.system(size: 12))
                    Text("CIVITAI API KEY")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button("Get Key ↗") {
                        if let url = URL(string: "https://civitai.com/user/account#api-keys") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .font(.system(size: 9, weight: .semibold))
                    .buttonStyle(.plain)
                    .foregroundColor(.blue)
                }

                HStack {
                    if showApiKey {
                        TextField("Paste API key", text: $monitor.apiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                    } else {
                        SecureField("Paste API key", text: $monitor.apiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                    }

                    Button(action: { showApiKey.toggle() }) {
                        Image(systemName: showApiKey ? "eye.slash" : "eye")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Text("Validates live workflow cluster errors directly via Orchestration API.")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.06), lineWidth: 1))
            )

            // Cookie Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "safari.fill")
                        .foregroundColor(.blue)
                        .font(.system(size: 12))
                    Text("BROWSER SESSION COOKIE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                }

                HStack {
                    if showCookie {
                        TextField("__Secure-civitai-token", text: $monitor.sessionCookie)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                    } else {
                        SecureField("__Secure-civitai-token", text: $monitor.sessionCookie)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                    }

                    Button(action: { showCookie.toggle() }) {
                        Image(systemName: showCookie ? "eye.slash" : "eye")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Text("Optional. Injected into background WebKit to bypass onboarding modals.")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.06), lineWidth: 1))
            )

            // Test Connection
            HStack {
                Button(action: testConnection) {
                    HStack(spacing: 5) {
                        if isTesting {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "bolt.horizontal.fill")
                        }
                        Text("Test Connection")
                    }
                    .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isTesting || monitor.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()

                if let res = testResult {
                    Text(res)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(res.contains("Valid") ? .green : .red)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Diagnostics Tab
    private var diagnosticsContent: some View {
        VStack(spacing: 8) {
            HStack {
                HStack(spacing: 4) {
                    Circle().fill(Color.green).frame(width: 6, height: 6)
                    Text("LIVE ENGINE LOGS")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button("Copy") {
                    let text = monitor.debugLogs.joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .font(.system(size: 9))
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Button("Clear") {
                    monitor.debugLogs.removeAll()
                }
                .font(.system(size: 9))
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    if monitor.debugLogs.isEmpty {
                        Text("No logs yet. Click Refresh to run probes.")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(monitor.debugLogs, id: \.self) { line in
                            Text(line)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundColor(.primary.opacity(0.85))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .frame(height: 140)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.black.opacity(0.25))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.08), lineWidth: 1))
            )

            HStack {
                Text("\(monitor.debugLogs.count) entries")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
                Spacer()
                Button("Run Probes Now") {
                    monitor.performCheck()
                }
                .font(.system(size: 9))
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(0.04))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.06), lineWidth: 1))
        )
    }

    // MARK: - About Tab
    private var aboutContent: some View {
        VStack(spacing: 10) {
            Image(systemName: "waveform.path.ecg.rectangle.fill")
                .font(.system(size: 32))
                .foregroundColor(.accentColor)

            Text("CivitaiStatus")
                .font(.system(size: 15, weight: .bold))

            Text("Real-Time macOS Menu Bar Health & Cluster Monitor")
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Divider()
                .padding(.vertical, 2)

            HStack(spacing: 10) {
                Button("GitHub ↗") {
                    if let url = URL(string: "https://github.com/wieserd/civitai-status-app") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Status Page ↗") {
                    if let url = URL(string: "https://status.civitai.com/status/public") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Text("Open source under GNU General Public License v3.0")
                .font(.system(size: 9))
                .foregroundColor(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(0.04))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.06), lineWidth: 1))
        )
    }

    private func testConnection() {
        isTesting = true
        testResult = nil

        Task {
            let key = monitor.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URL(string: "https://orchestration.civitai.com/v2/consumer/workflows?take=1") else {
                isTesting = false
                testResult = "Invalid URL"
                return
            }

            var req = URLRequest(url: url)
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            req.timeoutInterval = 6.0

            do {
                let (_, response) = try await URLSession.shared.data(for: req)
                if let http = response as? HTTPURLResponse {
                    if http.statusCode == 200 {
                        testResult = "✅ Key Valid: Connected"
                    } else if http.statusCode == 401 {
                        testResult = "❌ Unauthorized: Invalid Key"
                    } else {
                        testResult = "HTTP \(http.statusCode)"
                    }
                }
            } catch {
                testResult = "Error: \(error.localizedDescription)"
            }
            isTesting = false
        }
    }
}
