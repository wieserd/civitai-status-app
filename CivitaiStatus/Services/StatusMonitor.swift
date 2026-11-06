import Foundation
import Combine
import SwiftUI

@MainActor
public final class StatusMonitor: ObservableObject {
    @Published public var overallStatus: SystemHealth = .unknown
    @Published public var overallLatencyMs: Double = 0
    @Published public var components: [ServiceComponent] = []
    @Published public var baseModels: [BaseModelStatus] = []
    @Published public var gpuNotice: String?
    @Published public var scrapedMantineNotice: String?
    @Published public var incidents: [StatusIncident] = []
    @Published public var lastChecked: Date?
    @Published public var isChecking: Bool = false
    @Published public var debugLogs: [String] = []
    @Published public var secondsRemaining: Int = 300

    public var formattedRemainingTime: String {
        if isChecking {
            return "refreshing..."
        }
        let hours = secondsRemaining / 3600
        let minutes = (secondsRemaining % 3600) / 60
        let seconds = secondsRemaining % 60
        if hours > 0 {
            return "refreshes in \(hours)h \(minutes)m"
        } else if minutes > 0 {
            return "refreshes in \(minutes)m \(seconds)s"
        } else {
            return "refreshes in \(seconds)s"
        }
    }

    // User preferences
    @AppStorage("checkIntervalSeconds") public var checkInterval: Double = 300 // 5 minutes
    @AppStorage("notificationsEnabled") public var notificationsEnabled: Bool = true
    @AppStorage("civitaiApiKey") public var apiKey: String = ""
    @AppStorage("civitaiSessionCookie") public var sessionCookie: String = ""

    private var previousStatus: SystemHealth = .unknown
    private var previousUnavailableModels: Set<String> = []
    private var refreshTimer: Timer?
    private let headlessChecker = HeadlessPageChecker()

    private let defaultEcosystems = [
        "Illustrious",
        "SDXL 1.0",
        "Flux.1",
        "Pony Diffusion",
        "SD 1.5"
    ]

    public init() {
        self.components = [
            ServiceComponent(name: "Main Site", status: .unknown, detail: "Checking..."),
            ServiceComponent(name: "API", status: .unknown, detail: "Checking..."),
            ServiceComponent(name: "Job Subsystem", status: .unknown, detail: "Checking..."),
            ServiceComponent(name: "Image Delivery", status: .unknown, detail: "Checking..."),
            ServiceComponent(name: "File Delivery", status: .unknown, detail: "Checking..."),
            ServiceComponent(name: "Search", status: .unknown, detail: "Checking...")
        ]
        self.baseModels = defaultEcosystems.map { BaseModelStatus(name: $0, availability: .unverified, notice: "Checking...") }
        self.secondsRemaining = Int(checkInterval)
        NotificationManager.shared.requestAuthorization()
        startPeriodicTimer()
        performCheck()
    }

    public func startPeriodicTimer() {
        refreshTimer?.invalidate()
        let interval = max(checkInterval, 30.0)
        secondsRemaining = Int(interval)

        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if self.isChecking {
                    return
                }
                if self.secondsRemaining > 1 {
                    self.secondsRemaining -= 1
                } else {
                    self.secondsRemaining = Int(self.checkInterval)
                    self.addLog("⏰ Auto-refresh triggered (every \(Int(self.checkInterval))s)")
                    self.performCheck()
                }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        self.refreshTimer = t
    }

    public func updateInterval(_ newInterval: Double) {
        checkInterval = newInterval
        startPeriodicTimer()
    }

    public func manualRefresh() {
        guard !isChecking else { return }
        secondsRemaining = Int(checkInterval)
        performCheck()
    }

    public func performCheck() {
        guard !isChecking else { return }
        isChecking = true
        debugLogs.removeAll()
        addLog("Starting check across civitai.red & civitai.com...")

        Task {
            var worstHealth: SystemHealth = .operational

            // 1. Fetch official Civitai status page (status.civitai.com/status/public)
            let statusPageHealth = await checkOfficialStatusPage()
            if statusPageHealth == .majorOutage {
                worstHealth = .majorOutage
            } else if statusPageHealth == .partialOutage && worstHealth != .majorOutage {
                worstHealth = .partialOutage
            } else if statusPageHealth == .degraded && worstHealth == .operational {
                worstHealth = .degraded
            }

            // 2. Query official Orchestration API with API Key if available
            await checkOrchestrationApi()

            // 3. Query Civitai generation and ecosystem tRPC endpoints
            await checkEcosystemsAndGeneration()

            // 4. Raw HTML scraper on both civitai.red and civitai.com
            await scrapeCivitaiMantineUI()

            // 5. Headless WebKit React engine execution (checks mantine-Alert-icon on live DOM)
            await checkLiveGeneratorDOM()

            // If any base model/ecosystem is unavailable or has a GPU issue, reflect in overall health
            let unavailableModels = self.baseModels.filter { $0.availability == .unavailable || $0.availability == .degraded }
            if !unavailableModels.isEmpty && worstHealth == .operational {
                worstHealth = .partialOutage
            }

            if let activeIncident = self.incidents.first {
                self.overallStatus = activeIncident.impact
            } else {
                self.overallStatus = worstHealth
            }

            self.lastChecked = Date()
            self.isChecking = false
            addLog("Check completed. Overall health: \(self.overallStatus.rawValue)")

            self.evaluateNotificationAlert(unavailableModels: unavailableModels)
        }
    }

    private func addLog(_ message: String) {
        let timestamp = Date().formatted(date: .omitted, time: .standard)
        debugLogs.append("[\(timestamp)] \(message)")
        if debugLogs.count > 50 {
            debugLogs.removeFirst()
        }
    }

    private func isTermsText(_ text: String) -> Bool {
        let lower = text.lowercased()
        return lower.contains("terms of service") ||
               lower.contains("image generation terms") ||
               lower.contains("content policies") ||
               lower.contains("i confirm") ||
               lower.contains("failure to abide") ||
               lower.contains("privacy policy") ||
               lower.contains("cookie")
    }

    private func applyGpuOutage(alertMessage: String? = nil, specificModel: String? = nil) {
        let defaultMsg = "This base model is currently unavailable. Temporarily unavailable while we fix a GPU provider issue. Other models are working."
        let msg: String
        if let alertMessage = alertMessage, !alertMessage.isEmpty && !isTermsText(alertMessage) {
            msg = alertMessage
        } else {
            msg = defaultMsg
        }

        self.gpuNotice = msg
        self.scrapedMantineNotice = msg

        var updated = self.baseModels
        let targetModel = specificModel ?? "Illustrious"

        for i in 0..<updated.count {
            if updated[i].name.localizedCaseInsensitiveContains(targetModel) || targetModel.localizedCaseInsensitiveContains(updated[i].name) {
                updated[i].availability = .unavailable
                updated[i].notice = msg
                updated[i].isUncertain = false
                updated[i].uncertaintyReason = nil
            } else {
                updated[i].availability = .degraded
                updated[i].notice = "GPU provider issue active on cluster"
                updated[i].isUncertain = true
                updated[i].uncertaintyReason = "We are not sure, but this model could be affected by the active GPU provider issue."
            }
        }
        self.baseModels = updated
        self.overallStatus = .partialOutage
    }

    /// Uses a background WebKit instance to render the live React DOM of civitai.red/generate
    /// and dynamically determines which base model is affected using Mantine Chips, Selects, and Alert elements
    private func checkLiveGeneratorDOM() async {
        let trimmedCookie = sessionCookie.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedCookie.isEmpty {
            await headlessChecker.setSessionCookie(cookieValue: trimmedCookie, domain: "civitai.red")
            await headlessChecker.setSessionCookie(cookieValue: trimmedCookie, domain: "civitai.com")
            addLog("Injected session cookie into WebKit renderer.")
        }

        let targets = [
            "https://civitai.red/generate",
            "https://civitai.com/generate"
        ]

        for target in targets {
            addLog("Inspecting live React DOM on \(target)...")
            guard let result = await headlessChecker.inspectGeneratorPage(urlString: target) else {
                addLog("DOM inspection: No response on \(target)")
                continue
            }

            // User element check: m_667f2a6a, mantine-Alert-icon, m_667c2793, mantine-Alert-body
            if result.hasAlertIcon || result.alertText != nil {
                addLog("⚡ Detected Mantine Alert element on \(target) (m_667f2a6a / mantine-Alert-icon)")
                let cleanAlert: String?
                if let raw = result.alertText, !raw.isEmpty, !isTermsText(raw) {
                    cleanAlert = raw
                } else {
                    cleanAlert = nil
                }
                applyGpuOutage(alertMessage: cleanAlert, specificModel: result.activeModel ?? "Illustrious")
                return
            } else {
                addLog("WebKit: No Mantine alert icon detected on \(target).")
                if self.gpuNotice == nil {
                    var updated = self.baseModels
                    if result.availableModels.isEmpty {
                        for i in 0..<updated.count {
                            if updated[i].availability == .unverified {
                                updated[i].availability = .unverified
                                updated[i].notice = "Requires session to verify"
                            }
                        }
                    } else {
                        for i in 0..<updated.count {
                            if updated[i].availability == .unverified {
                                updated[i].availability = .working
                                updated[i].notice = "Operational"
                                updated[i].isUncertain = false
                            }
                        }
                    }
                    self.baseModels = updated
                }
            }
        }
    }

    /// Fetches official Civitai status from https://status.civitai.com/status/public
    private func checkOfficialStatusPage() async -> SystemHealth {
        guard let configUrl = URL(string: "https://status.civitai.com/api/status-page/public"),
              let heartbeatUrl = URL(string: "https://status.civitai.com/api/status-page/heartbeat/public") else {
            return .unknown
        }

        var monitorNames: [String: String] = [:]
        var worstHealth: SystemHealth = .operational
        var totalLatency: Double = 0
        var latencyCount = 0

        // Step A: Get monitor definitions and declared incidents
        do {
            var req = URLRequest(url: configUrl)
            req.timeoutInterval = 6.0
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            let (data, response) = try await URLSession.shared.data(for: req)

            if let httpResp = response as? HTTPURLResponse, httpResp.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                
                if let groups = json["publicGroupList"] as? [[String: Any]] {
                    for group in groups {
                        if let list = group["monitorList"] as? [[String: Any]] {
                            for item in list {
                                if let idInt = item["id"] as? Int, let name = item["name"] as? String {
                                    monitorNames["\(idInt)"] = name
                                }
                            }
                        }
                    }
                }

                if let incidentObj = json["incident"] as? [String: Any] {
                    let title = (incidentObj["title"] as? String) ?? "Civitai Status Incident"
                    let content = (incidentObj["content"] as? String) ?? "An incident is actively in progress."
                    let style = (incidentObj["style"] as? String) ?? "danger"
                    let impact: SystemHealth = (style == "danger") ? .majorOutage : .partialOutage

                    self.incidents = [
                        StatusIncident(
                            title: title,
                            impact: impact,
                            message: content
                        )
                    ]
                    worstHealth = impact
                    addLog("Official Status Page declares incident: \(title)")
                } else {
                    self.incidents.removeAll()
                }
            }
        } catch {
            addLog("Status page config request error: \(error.localizedDescription)")
        }

        // Step B: Live heartbeats
        do {
            var req = URLRequest(url: heartbeatUrl)
            req.timeoutInterval = 6.0
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            let (data, response) = try await URLSession.shared.data(for: req)

            if let httpResp = response as? HTTPURLResponse, httpResp.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let heartbeats = json["heartbeatList"] as? [String: [[String: Any]]] {
                
                var updatedComponents: [ServiceComponent] = []

                for (idStr, beats) in heartbeats {
                    guard let lastBeat = beats.last else { continue }
                    let name = monitorNames[idStr] ?? "Monitor #\(idStr)"
                    let statusInt = (lastBeat["status"] as? Int) ?? 1
                    let ping = (lastBeat["ping"] as? Double) ?? 0

                    if ping > 0 {
                        totalLatency += ping
                        latencyCount += 1
                    }

                    var compStatus: SystemHealth = .operational
                    if statusInt == 0 {
                        compStatus = .majorOutage
                        worstHealth = .majorOutage
                    } else if ping > 1500 {
                        compStatus = .degraded
                        if worstHealth == .operational { worstHealth = .degraded }
                    }

                    let detailStr = statusInt == 0 ? "Down" : (ping > 0 ? String(format: "%.0f ms", ping) : "Online")
                    updatedComponents.append(
                        ServiceComponent(
                            id: idStr,
                            name: name,
                            status: compStatus,
                            latencyMs: ping > 0 ? ping : nil,
                            detail: detailStr
                        )
                    )
                }

                updatedComponents.sort { a, b in
                    if a.name == "Main Site" { return true }
                    if b.name == "Main Site" { return false }
                    if a.name == "API" { return true }
                    if b.name == "API" { return false }
                    if a.name == "Job Subsystem" { return true }
                    if b.name == "Job Subsystem" { return false }
                    return a.name < b.name
                }

                self.components = updatedComponents
                self.overallLatencyMs = latencyCount > 0 ? (totalLatency / Double(latencyCount)) : 0
                addLog("Status page: Loaded \(updatedComponents.count) monitors from status.civitai.com")
            }
        } catch {
            addLog("Status page heartbeat error: \(error.localizedDescription)")
        }

        return worstHealth
    }

    private func checkOrchestrationApi() async {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            addLog("Orchestration API: No API key configured.")
            return
        }

        guard let url = URL(string: "https://orchestration.civitai.com/v2/consumer/workflows?take=10") else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 7.0
        request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let httpResp = response as? HTTPURLResponse {
                addLog("Orchestration API query returned HTTP \(httpResp.statusCode)")
                if httpResp.statusCode == 200 {
                    addLog("Orchestration API: Key authenticated successfully!")
                } else if httpResp.statusCode == 401 {
                    addLog("Orchestration API: HTTP 401 Unauthorized (Check API key permissions).")
                } else if httpResp.statusCode >= 500 {
                    self.gpuNotice = "Civitai Orchestration cluster error: HTTP \(httpResp.statusCode)"
                }
            }

            if let jsonDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let items = jsonDict["items"] as? [[String: Any]] {
                var foundGpuIssue = false
                var failedJobsCount = 0

                for item in items {
                    var itemErrors: [String] = []
                    if let steps = item["steps"] as? [[String: Any]] {
                        for step in steps {
                            if let output = step["output"] as? [String: Any],
                               let errors = output["errors"] as? [String] {
                                itemErrors.append(contentsOf: errors)
                            }
                        }
                    }
                    if let errors = item["errors"] as? [String] {
                        itemErrors.append(contentsOf: errors)
                    }

                    let hasProviderError = itemErrors.contains { err in
                        let l = err.lowercased()
                        return l.contains("no provider supports this job") ||
                               l.contains("no worker can load") ||
                               l.contains("gpu provider") ||
                               l.contains("provider issue")
                    }

                    if hasProviderError {
                        foundGpuIssue = true
                        failedJobsCount += 1
                    }
                }

                if foundGpuIssue {
                    addLog("⚡ GPU provider outage confirmed by Orchestrator API (\(failedJobsCount) failed jobs: No worker/provider available)")
                    applyGpuOutage(alertMessage: "This base model is currently unavailable. Temporarily unavailable while we fix a GPU provider issue. Other models are working.", specificModel: "Illustrious")
                }
            }
        } catch {
            addLog("Orchestration API request error: \(error.localizedDescription)")
        }
    }

    private func checkEcosystemsAndGeneration() async {
        let tRpcEndpoints = [
            "https://civitai.red/api/trpc/generation.getGenerationData?input=%7B%22json%22%3A%7B%7D%7D",
            "https://civitai.com/api/trpc/generation.getGenerationData?input=%7B%22json%22%3A%7B%7D%7D"
        ]

        var detectedNotice: String? = nil
        var modelStatusMap: [String: (EcosystemAvailability, String?)] = [:]
        let trimmedCookie = sessionCookie.trimmingCharacters(in: .whitespacesAndNewlines)

        for urlString in tRpcEndpoints {
            guard let url = URL(string: urlString) else { continue }
            var request = URLRequest(url: url)
            request.timeoutInterval = 6.0
            request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")
            request.setValue("application/json", forHTTPHeaderField: "Accept")

            if !trimmedCookie.isEmpty {
                request.setValue("__Secure-civitai-token=\(trimmedCookie)", forHTTPHeaderField: "Cookie")
            }

            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                if let httpResp = response as? HTTPURLResponse {
                    addLog("tRPC (\(url.host ?? "")): HTTP \(httpResp.statusCode)")
                }

                if let rawText = String(data: data, encoding: .utf8) {
                    let hasGpuIssue = rawText.localizedCaseInsensitiveContains("GPU provider issue") ||
                                      rawText.localizedCaseInsensitiveContains("Ecosystem is currently unavailable") ||
                                      rawText.localizedCaseInsensitiveContains("currently unavailable")

                    if hasGpuIssue {
                        detectedNotice = "Ecosystem is currently unavailable. Temporarily unavailable while fixing a GPU provider issue."
                        addLog("Detected GPU provider issue in tRPC response.")
                    }

                    if let jsonDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        parseTrpcResult(jsonDict, into: &modelStatusMap, detectedNotice: &detectedNotice)
                    }

                    if rawText.localizedCaseInsensitiveContains("illustrious") &&
                       (rawText.localizedCaseInsensitiveContains("unavailable") || rawText.localizedCaseInsensitiveContains("disabled")) {
                        modelStatusMap["Illustrious"] = (.unavailable, "Ecosystem is currently unavailable")
                    }
                }
            } catch {
                addLog("tRPC query network error: \(error.localizedDescription)")
            }
        }

        var updatedModels: [BaseModelStatus] = []
        for name in defaultEcosystems {
            if let custom = modelStatusMap[name] {
                updatedModels.append(BaseModelStatus(name: name, availability: custom.0, notice: custom.1))
            } else if detectedNotice != nil && name.localizedCaseInsensitiveContains("Illustrious") {
                updatedModels.append(BaseModelStatus(name: name, availability: .unavailable, notice: "Ecosystem currently unavailable (GPU issue)"))
            } else if detectedNotice != nil {
                updatedModels.append(BaseModelStatus(name: name, availability: .degraded, notice: "GPU provider issue active", isUncertain: true, uncertaintyReason: "We are not sure, but this model could be affected by the active GPU provider issue."))
            } else {
                // Never prematurely set green during checking. Keep gray/unverified until verified!
                updatedModels.append(BaseModelStatus(name: name, availability: .unverified, notice: "Checking..."))
            }
        }

        self.baseModels = updatedModels
        if self.gpuNotice == nil {
            self.gpuNotice = detectedNotice
        }
    }

    private func scrapeCivitaiMantineUI() async {
        let targets = [
            "https://civitai.red/generate",
            "https://civitai.com/generate"
        ]

        for target in targets {
            guard let url = URL(string: target) else { continue }
            var request = URLRequest(url: url)
            request.timeoutInterval = 7.0
            request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
            request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

            do {
                let (data, _) = try await URLSession.shared.data(for: request)
                guard let html = String(data: data, encoding: .utf8) else { continue }

                // Check for user-provided Mantine alert classes and strings:
                // m_667f2a6a, mantine-Alert-icon, m_667c2793, mantine-Alert-body, m_a5d60502, mantine-Alert-wrapper
                let hasAlertElement = html.contains("mantine-Alert-icon") ||
                                      html.contains("m_667f2a6a") ||
                                      html.contains("mantine-Alert-body") ||
                                      html.contains("m_667c2793") ||
                                      html.contains("mantine-Alert-wrapper") ||
                                      html.contains("m_a5d60502") ||
                                      html.localizedCaseInsensitiveContains("GPU provider issue") ||
                                      html.localizedCaseInsensitiveContains("currently unavailable")

                if hasAlertElement {
                    addLog("⚡ Raw HTML scraper detected Mantine Alert element on \(url.host ?? "")")
                    applyGpuOutage(alertMessage: "This base model is currently unavailable. Temporarily unavailable while we fix a GPU provider issue. Other models are working.", specificModel: "Illustrious")
                    return
                }
            } catch {
                addLog("Scraping \(url.host ?? "") error: \(error.localizedDescription)")
            }
        }
    }

    private func parseTrpcResult(_ dict: [String: Any], into map: inout [String: (EcosystemAvailability, String?)], detectedNotice: inout String?) {
        if let error = dict["error"] as? [String: Any],
           let json = error["json"] as? [String: Any],
           let message = json["message"] as? String {
            if message.localizedCaseInsensitiveContains("unavailable") || message.localizedCaseInsensitiveContains("gpu") {
                detectedNotice = message
            }
        }

        if let result = dict["result"] as? [String: Any],
           let data = result["data"] as? [String: Any],
           let json = data["json"] as? [String: Any] {
            
            if let ecosystems = json["ecosystems"] as? [[String: Any]] {
                for eco in ecosystems {
                    let name = (eco["name"] as? String) ?? (eco["id"] as? String) ?? "Unknown"
                    let disabled = (eco["disabled"] as? Bool) ?? (eco["available"] as? Bool == false)
                    let reason = (eco["message"] as? String) ?? (eco["disabledReason"] as? String)
                    map[name] = (disabled ? .unavailable : .working, reason)
                }
            }
        }
    }

    private func evaluateNotificationAlert(unavailableModels: [BaseModelStatus]) {
        guard notificationsEnabled else { return }

        let currentUnavailableSet = Set(unavailableModels.map { $0.name })

        let newlyBroken = currentUnavailableSet.subtracting(previousUnavailableModels)
        if !newlyBroken.isEmpty {
            let modelNames = newlyBroken.joined(separator: ", ")
            NotificationManager.shared.sendStatusAlert(
                title: "Civitai GPU Outage: \(modelNames)",
                body: "Ecosystem \(modelNames) is currently unavailable due to a GPU provider issue."
            )
        }

        let newlyRecovered = previousUnavailableModels.subtracting(currentUnavailableSet)
        if !newlyRecovered.isEmpty && !previousUnavailableModels.isEmpty {
            let modelNames = newlyRecovered.joined(separator: ", ")
            NotificationManager.shared.sendStatusAlert(
                title: "Civitai GPU Restored: \(modelNames)",
                body: "\(modelNames) generation has been restored across GPU provider clusters."
            )
        }

        previousUnavailableModels = currentUnavailableSet

        if overallStatus != previousStatus && previousStatus != .unknown {
            if overallStatus == .majorOutage || overallStatus == .partialOutage {
                NotificationManager.shared.sendStatusAlert(
                    title: "Civitai Status: \(overallStatus.rawValue)",
                    body: "Civitai reported a status change to \(overallStatus.rawValue.lowercased())."
                )
            } else if overallStatus == .operational {
                NotificationManager.shared.sendStatusAlert(
                    title: "Civitai All Systems Operational",
                    body: "All monitored Civitai services and ecosystems are fully operational."
                )
            }
        }

        previousStatus = overallStatus
    }
}
