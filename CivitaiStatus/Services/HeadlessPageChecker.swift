import Foundation
import WebKit

public struct DOMInspectionResult: Codable {
    public let hasAlertIcon: Bool
    public let alertText: String?
    public let activeModel: String?
    public let disabledModels: [String]
    public let availableModels: [String]
}

@MainActor
public final class HeadlessPageChecker: NSObject, WKNavigationDelegate {
    private var webView: WKWebView?
    private var continuation: CheckedContinuation<DOMInspectionResult?, Never>?
    private var timeoutTask: Task<Void, Never>?

    public override init() {
        super.init()
        let config = WKWebViewConfiguration()
        let wv = WKWebView(frame: CGRect(x: 0, y: 0, width: 900, height: 700), configuration: config)
        wv.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
        self.webView = wv
        wv.navigationDelegate = self
    }

    public func setSessionCookie(cookieValue: String, domain: String) async {
        guard !cookieValue.isEmpty, let store = webView?.configuration.websiteDataStore.httpCookieStore else { return }
        let properties: [HTTPCookiePropertyKey: Any] = [
            .name: "__Secure-civitai-token",
            .value: cookieValue,
            .domain: domain,
            .path: "/",
            .secure: true
        ]
        if let cookie = HTTPCookie(properties: properties) {
            await store.setCookie(cookie)
        }
    }

    public func inspectGeneratorPage(urlString: String) async -> DOMInspectionResult? {
        guard let url = URL(string: urlString) else { return nil }

        return await withCheckedContinuation { cont in
            self.continuation = cont
            
            // Safety timeout after 10 seconds
            self.timeoutTask?.cancel()
            self.timeoutTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                if let cont = self?.continuation {
                    self?.continuation = nil
                    cont.resume(returning: nil)
                }
            }

            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 8.0)
            self.webView?.load(request)
        }
    }

    public nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Allow client-side React & Mantine to mount
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            let inspectScript = """
            (function() {
                var KNOWN_BASE_MODELS = [
                    "illustrious", "sdxl", "pony", "flux", "sd 1.5", "sd 3.5",
                    "stable diffusion", "cascade", "noobai", "animagine"
                ];

                function normalizeModelName(raw) {
                    if (!raw) return null;
                    var lower = raw.toLowerCase().trim();
                    for (var i = 0; i < KNOWN_BASE_MODELS.length; i++) {
                        if (lower.indexOf(KNOWN_BASE_MODELS[i]) !== -1) {
                            if (lower.indexOf("illustrious") !== -1) return "Illustrious";
                            if (lower.indexOf("sdxl") !== -1) return "SDXL 1.0";
                            if (lower.indexOf("pony") !== -1) return "Pony Diffusion";
                            if (lower.indexOf("flux") !== -1) return "Flux.1";
                            if (lower.indexOf("sd 1.5") !== -1 || lower.indexOf("v1.5") !== -1) return "SD 1.5";
                            if (lower.indexOf("sd 3.5") !== -1) return "SD 3.5";
                            return raw.trim();
                        }
                    }
                    return null;
                }

                // Check specifically for elements identified on civitai.red:
                // m_667f2a6a, mantine-Alert-icon, m_667c2793, mantine-Alert-body, m_a5d60502, mantine-Alert-wrapper
                var alertIcons = document.querySelectorAll('.mantine-Alert-icon, .m_667f2a6a, [class*="mantine-Alert-icon"]');
                var alertBodies = document.querySelectorAll('.mantine-Alert-body, .m_667c2793, [class*="mantine-Alert-body"]');
                var alertWrappers = document.querySelectorAll('.mantine-Alert-wrapper, .m_a5d60502, [class*="mantine-Alert-wrapper"]');

                var hasAlertIcon = (alertIcons.length > 0 || alertBodies.length > 0 || alertWrappers.length > 0);

                var alertText = null;
                for (var i = 0; i < alertBodies.length; i++) {
                    var t = alertBodies[i].innerText ? alertBodies[i].innerText.trim() : "";
                    if (t.length > 0) {
                        alertText = t;
                        break;
                    }
                }

                // Scan chips/models
                var disabledList = [];
                var availableList = [];
                var activeModel = null;

                var chips = document.querySelectorAll(
                    '.mantine-Chip-root, [class*="mantine-Chip-root"], ' +
                    '.mantine-SegmentedControl-control, [role="tab"], ' +
                    '.mantine-Radio-root, button[data-checked], [data-active]'
                );

                chips.forEach(function(chip) {
                    var text = chip.innerText ? chip.innerText.trim() : "";
                    var validModel = normalizeModelName(text);
                    if (!validModel) return;

                    var isDisabled = chip.getAttribute('data-disabled') === 'true' ||
                                     chip.getAttribute('aria-disabled') === 'true' ||
                                     chip.querySelector(':disabled') !== null ||
                                     chip.classList.contains('mantine-Chip-disabled');

                    var isChecked = chip.getAttribute('data-checked') === 'true' ||
                                    chip.getAttribute('aria-selected') === 'true' ||
                                    chip.getAttribute('data-active') === 'true' ||
                                    chip.querySelector(':checked') !== null ||
                                    chip.classList.contains('mantine-Chip-checked');

                    if (isChecked && !activeModel) {
                        activeModel = validModel;
                    }

                    if (isDisabled) {
                        if (disabledList.indexOf(validModel) === -1) disabledList.push(validModel);
                    } else {
                        if (availableList.indexOf(validModel) === -1) availableList.push(validModel);
                    }
                });

                return JSON.stringify({
                    hasAlertIcon: hasAlertIcon,
                    alertText: alertText,
                    activeModel: activeModel,
                    disabledModels: disabledList,
                    availableModels: availableList
                });
            })();
            """

            webView.evaluateJavaScript(inspectScript) { result, _ in
                self?.timeoutTask?.cancel()
                if let cont = self?.continuation {
                    self?.continuation = nil
                    if let jsonString = result as? String,
                       let data = jsonString.data(using: .utf8),
                       let parsed = try? JSONDecoder().decode(DOMInspectionResult.self, from: data) {
                        cont.resume(returning: parsed)
                    } else {
                        cont.resume(returning: nil)
                    }
                }
            }
        }
    }

    public nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.timeoutTask?.cancel()
            if let cont = self?.continuation {
                self?.continuation = nil
                cont.resume(returning: nil)
            }
        }
    }

    public nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.timeoutTask?.cancel()
            if let cont = self?.continuation {
                self?.continuation = nil
                cont.resume(returning: nil)
            }
        }
    }
}
