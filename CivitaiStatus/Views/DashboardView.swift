import SwiftUI

public struct DashboardView: View {
    @ObservedObject var monitor: StatusMonitor
    @State private var showSettings = false
    @State private var showBaseModels = true
    @State private var showInfrastructure = true
    @State private var showDiagnostics = false

    public init(monitor: StatusMonitor) {
        self.monitor = monitor
    }

    public var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Civitai Health")
                        .font(.system(size: 15, weight: .bold))
                    Text("Live Service & Ecosystem Monitor")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                StatusBadgeView(status: monitor.overallStatus)
            }

            // Latency Bar & Metrics
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Average Latency")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(String(format: "%.0f ms", monitor.overallLatencyMs))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(latencyColor(monitor.overallLatencyMs))
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.1))
                            .frame(height: 5)

                        Capsule()
                            .fill(latencyColor(monitor.overallLatencyMs))
                            .frame(width: min(geo.size.width * CGFloat(monitor.overallLatencyMs / 2000.0), geo.size.width), height: 5)
                    }
                }
                .frame(height: 5)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))

            // Active GPU Provider Incident Banner
            if let notice = monitor.gpuNotice {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text("Ecosystem / GPU Notice")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.orange)
                        Spacer()
                        if monitor.scrapedMantineNotice != nil {
                            HStack(spacing: 3) {
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.system(size: 9))
                                    .foregroundColor(.green)
                                Text("Mantine Scraped")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    Text(notice)
                        .font(.system(size: 11))
                        .foregroundColor(.primary.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
            } else if let incident = monitor.incidents.first {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text(incident.title)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.orange)
                    }
                    Text(incident.message)
                        .font(.system(size: 11))
                        .foregroundColor(.primary.opacity(0.85))
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
            }

            // GPU Generator & Base Models Breakdown
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("GENERATION ECOSYSTEMS")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: { showBaseModels.toggle() }) {
                        Image(systemName: showBaseModels ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                if showBaseModels {
                    VStack(spacing: 5) {
                        ForEach(monitor.baseModels) { bm in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(bm.availability.badgeColor)
                                    .frame(width: 8, height: 8)

                                Text(bm.name)
                                    .font(.system(size: 11, weight: .medium))

                                Spacer()

                                HStack(spacing: 4) {
                                    Text(bm.availability.rawValue)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(bm.availability.badgeColor)

                                    if bm.isUncertain {
                                        Image(systemName: "questionmark.circle.fill")
                                            .font(.system(size: 9))
                                            .foregroundColor(.orange)
                                            .help(bm.uncertaintyReason ?? "We are not sure, but this model could be affected by the active GPU provider issue.")
                                    }
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(bm.availability.badgeColor.opacity(0.12))
                                )
                                .help(bm.isUncertain ? (bm.uncertaintyReason ?? "") : (bm.notice ?? ""))
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))

            // Monitored Infrastructure Components
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("CORE INFRASTRUCTURE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: { showInfrastructure.toggle() }) {
                        Image(systemName: showInfrastructure ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                if showInfrastructure {
                    VStack(spacing: 4) {
                        ForEach(monitor.components) { comp in
                            ComponentRowView(component: comp)
                        }
                    }
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))

            // Settings Toggle Area
            if showSettings {
                VStack(alignment: .leading, spacing: 10) {
                    Divider()

                    Toggle("Enable Notifications", isOn: $monitor.notificationsEnabled)
                        .font(.system(size: 11, weight: .medium))

                    HStack {
                        Text("Check Frequency:")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { monitor.checkInterval },
                            set: { monitor.updateInterval($0) }
                        )) {
                            Text("1 min").tag(Double(60))
                            Text("5 min").tag(Double(300))
                            Text("15 min").tag(Double(900))
                            Text("30 min").tag(Double(1800))
                        }
                        .labelsHidden()
                        .frame(width: 90)
                    }

                    // API Key Field
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Civitai API Key:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)

                        SecureField("Paste API Key here", text: $monitor.apiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))

                        HStack {
                            Text("Used to query Civitai Orchestration API.")
                                .font(.system(size: 9))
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
                    }

                    // Optional Cookie
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Browser Cookie (Optional):")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)

                        SecureField("Paste __Secure-civitai-token here", text: $monitor.sessionCookie)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))

                        Text("Civitai's web tRPC routes require this cookie to mirror your browser's exact generator view.")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }

                    // Diagnostics Box
                    DisclosureGroup("Diagnostics & Live Log", isExpanded: $showDiagnostics) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 3) {
                                if monitor.debugLogs.isEmpty {
                                    Text("No logs yet. Click Refresh below.")
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundColor(.secondary)
                                } else {
                                    ForEach(monitor.debugLogs, id: \.self) { log in
                                        Text(log)
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(height: 90)
                        .padding(6)
                        .background(Color.primary.opacity(0.04))
                        .cornerRadius(6)
                    }
                    .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 4)
            }

            Divider()

            // Footer / Actions
            HStack(spacing: 8) {
                if let last = monitor.lastChecked {
                    Text(last.formatted(date: .omitted, time: .standard))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: { showSettings.toggle() }) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("Settings")

                Button(action: {
                    if let url = URL(string: "https://status.civitai.com/status/public") {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    Image(systemName: "safari")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("Open Civitai Status Page")

                Button(action: { monitor.performCheck() }) {
                    if monitor.isChecking {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                }
                .buttonStyle(.plain)
                .disabled(monitor.isChecking)
                .help("Refresh Now")

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .font(.system(size: 11))
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 340)
    }

    private func latencyColor(_ ms: Double) -> Color {
        if ms <= 0 { return .gray }
        if ms < 600 { return .green }
        if ms < 1500 { return .yellow }
        return .red
    }
}
