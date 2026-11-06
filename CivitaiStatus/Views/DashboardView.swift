import SwiftUI

public struct DashboardView: View {
    @ObservedObject var monitor: StatusMonitor
    @State private var showSettings = false
    @State private var showBaseModels = true
    @State private var showInfrastructure = true

    public init(monitor: StatusMonitor) {
        self.monitor = monitor
    }

    public var body: some View {
        Group {
            if showSettings {
                SettingsView(monitor: monitor, onBack: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSettings = false
                    }
                })
            } else {
                dashboardContent
            }
        }
        .frame(width: 340)
    }

    private var dashboardContent: some View {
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

            // Footer / Actions
            HStack(spacing: 8) {
                // Interactive countdown button with refresh icon and green text
                Button(action: {
                    monitor.manualRefresh()
                }) {
                    HStack(spacing: 4) {
                        if monitor.isChecking {
                            ProgressView()
                                .controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.green)
                        }

                        Text(monitor.formattedRemainingTime)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.green)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.green.opacity(0.12))
                    )
                }
                .buttonStyle(.plain)
                .disabled(monitor.isChecking)
                .help("Click to refresh immediately")

                Spacer()

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSettings = true
                    }
                }) {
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

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .font(.system(size: 11))
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
    }

    private func latencyColor(_ ms: Double) -> Color {
        if ms <= 0 { return .gray }
        if ms < 600 { return .green }
        if ms < 1500 { return .yellow }
        return .red
    }
}
