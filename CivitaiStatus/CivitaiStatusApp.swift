import SwiftUI

@main
struct CivitaiStatusApp: App {
    @StateObject private var monitor = StatusMonitor()

    var body: some Scene {
        MenuBarExtra {
            DashboardView(monitor: monitor)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: monitor.overallStatus.iconName)
                if monitor.overallStatus == .majorOutage || monitor.overallStatus == .partialOutage {
                    Text("Outage")
                        .font(.system(size: 9, weight: .bold))
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
