import SwiftUI

public struct SettingsView: View {
    @ObservedObject var monitor: StatusMonitor
    @ObservedObject private var loginManager = LaunchAtLoginManager.shared

    @State private var showApiKey = false
    @State private var showCookie = false
    @State private var testResult: String?
    @State private var isTesting = false

    public init(monitor: StatusMonitor) {
        self.monitor = monitor
    }

    private let intervals: [(Double, String)] = [
        (60, "1 Minute"),
        (120, "2 Minutes"),
        (300, "5 Minutes (Recommended)"),
        (600, "10 Minutes"),
        (900, "15 Minutes"),
        (1800, "30 Minutes"),
        (3600, "1 Hour"),
        (7200, "2 Hours"),
        (21600, "6 Hours"),
        (43200, "12 Hours"),
        (86400, "24 Hours")
    ]

    public var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            apiTab
                .tabItem {
                    Label("Civitai API", systemImage: "key.fill")
                }

            diagnosticsTab
                .tabItem {
                    Label("Diagnostics", systemImage: "terminal.fill")
                }

            aboutTab
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 480, height: 400)
        .padding(20)
    }

    // MARK: - General Tab
    private var generalTab: some View {
        Form {
            Section {
                Toggle("Launch at Login (Run on startup)", isOn: Binding(
                    get: { loginManager.isEnabled },
                    set: { loginManager.setEnabled($0) }
                ))
                .font(.system(size: 13, weight: .medium))

                Text("Automatically launches CivitaiStatus in the macOS menu bar when your Mac starts.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Divider()
                .padding(.vertical, 6)

            Section {
                Picker("Update Frequency:", selection: Binding(
                    get: { monitor.checkInterval },
                    set: { monitor.updateInterval($0) }
                )) {
                    ForEach(intervals, id: \.0) { item in
                        Text(item.1).tag(item.0)
                    }
                }
                .font(.system(size: 13))

                Text("Determines how often CivitaiStatus probes official monitors, generator DOM, and cluster workflows.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Divider()
                .padding(.vertical, 6)

            Section {
                Toggle("Enable System Notifications", isOn: $monitor.notificationsEnabled)
                    .font(.system(size: 13, weight: .medium))

                Text("Receive macOS notification banners when service degrades or when an outage recovers.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
        .padding()
    }

    // MARK: - API Tab
    private var apiTab: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Civitai API Key")
                        .font(.system(size: 13, weight: .medium))

                    HStack {
                        if showApiKey {
                            TextField("Paste API key here", text: $monitor.apiKey)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12, design: .monospaced))
                        } else {
                            SecureField("Paste API key here", text: $monitor.apiKey)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12, design: .monospaced))
                        }

                        Button(action: { showApiKey.toggle() }) {
                            Image(systemName: showApiKey ? "eye.slash" : "eye")
                                .font(.system(size: 12))
                        }
                        .buttonStyle(.plain)
                    }

                    Text("Used to query the Orchestration API and monitor GPU worker queue health.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }

            Divider()
                .padding(.vertical, 6)

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Browser Session Cookie (Optional)")
                        .font(.system(size: 13, weight: .medium))

                    HStack {
                        if showCookie {
                            TextField("__Secure-civitai-token", text: $monitor.sessionCookie)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12, design: .monospaced))
                        } else {
                            SecureField("__Secure-civitai-token", text: $monitor.sessionCookie)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12, design: .monospaced))
                        }

                        Button(action: { showCookie.toggle() }) {
                            Image(systemName: showCookie ? "eye.slash" : "eye")
                                .font(.system(size: 12))
                        }
                        .buttonStyle(.plain)
                    }

                    Text("Enables headless WebKit to authenticate past onboarding terms and mirror your exact session.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }

            Divider()
                .padding(.vertical, 6)

            HStack {
                Button(action: testConnection) {
                    if isTesting {
                        ProgressView().controlSize(.mini)
                    } else {
                        Text("Test Connection")
                    }
                }
                .disabled(isTesting || monitor.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if let res = testResult {
                    Text(res)
                        .font(.system(size: 11))
                        .foregroundColor(res.contains("Success") ? .green : .red)
                }
            }
        }
        .padding()
    }

    // MARK: - Diagnostics Tab
    private var diagnosticsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Live Probe Diagnostics Log")
                    .font(.system(size: 12, weight: .bold))

                Spacer()

                Button("Copy Logs") {
                    let text = monitor.debugLogs.joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .controlSize(.small)

                Button("Clear") {
                    monitor.debugLogs.removeAll()
                }
                .controlSize(.small)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    if monitor.debugLogs.isEmpty {
                        Text("No logs recorded yet. Trigger a refresh to inspect.")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(monitor.debugLogs, id: \.self) { line in
                            Text(line)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.primary.opacity(0.85))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.05)))

            HStack {
                Text("\(monitor.debugLogs.count) entries recorded")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)

                Spacer()

                Button("Run Probes Now") {
                    monitor.performCheck()
                }
                .controlSize(.small)
            }
        }
        .padding()
    }

    // MARK: - About Tab
    private var aboutTab: some View {
        VStack(spacing: 12) {
            Image(systemName: "antenna.radiowaves.left.and.right.circle.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)
                .foregroundColor(.accentColor)

            Text("CivitaiStatus")
                .font(.system(size: 18, weight: .bold))

            Text("Version 1.0.0 (Native macOS)")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            Text("Real-time menu bar monitor for Civitai service health, Uptime Kuma monitors, and GPU generation cluster status.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)

            Divider()
                .frame(width: 250)
                .padding(.vertical, 4)

            HStack(spacing: 16) {
                Button("GitHub Repository") {
                    if let url = URL(string: "https://github.com/wieserd/civitai-status-app") {
                        NSWorkspace.shared.open(url)
                    }
                }

                Button("Civitai Status Page") {
                    if let url = URL(string: "https://status.civitai.com/status/public") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            .controlSize(.small)

            Text("Licensed under GNU General Public License v3.0")
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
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
                        testResult = "✅ Success (Authenticated)"
                    } else if http.statusCode == 401 {
                        testResult = "❌ Unauthorized (Invalid Key)"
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
