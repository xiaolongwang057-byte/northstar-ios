import SwiftUI
import WebKit
import UIKit

struct WebViewContainer: UIViewRepresentable {
    let model: WebViewModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let wv = model.webView
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.handleRefresh), for: .valueChanged)
        wv.scrollView.refreshControl = refresh
        model.loadInitialIfNeeded()
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let model: WebViewModel

        init(model: WebViewModel) {
            self.model = model
            super.init()
        }

        @objc func handleRefresh() {
            model.webView.scrollView.refreshControl?.endRefreshing()
            model.reloadOrRetry()
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(WebNavPolicy.decide(url: navigationAction.request.url,
                                                navigationType: navigationAction.navigationType,
                                                isMainFrame: navigationAction.targetFrame?.isMainFrame == true))
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if navigationResponse.isForMainFrame,
               let http = navigationResponse.response as? HTTPURLResponse,
               http.statusCode == 404 {
                DispatchQueue.main.async { self.model.markFailed(domain: "HTTP", code: 404) }
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                webView.scrollView.refreshControl?.endRefreshing()
                self.model.markFinishedSuccess()
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            let e = error as NSError
            DispatchQueue.main.async {
                webView.scrollView.refreshControl?.endRefreshing()
                self.model.markFailed(domain: e.domain, code: e.code)
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let e = error as NSError
            DispatchQueue.main.async {
                webView.scrollView.refreshControl?.endRefreshing()
                self.model.markFailed(domain: e.domain, code: e.code)
            }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            DispatchQueue.main.async {
                self.model.markFailed(domain: "WebKitProcess", code: -1)
            }
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                DispatchQueue.main.async {
                    let host = (url.host ?? "").lowercased()
                    if host == "xuanduzhixuan.com" || host.hasSuffix(".xuanduzhixuan.com") {
                        webView.load(URLRequest(url: url))
                    } else if !host.contains("paypal.") {
                        UIApplication.shared.open(url)
                    }
                }
            }
            return nil
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            DispatchQueue.main.async {
                guard let root = self.topViewController() else {
                    completionHandler(false)
                    return
                }
                let ac = UIAlertController(title: "NorthStar Lab", message: message, preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: L10n.t("cancel"), style: .cancel) { _ in completionHandler(false) })
                ac.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
                root.present(ac, animated: true)
            }
        }

        private func topViewController() -> UIViewController? {
            for scene in UIApplication.shared.connectedScenes {
                guard let ws = scene as? UIWindowScene else { continue }
                for window in ws.windows where window.isKeyWindow {
                    var vc = window.rootViewController
                    while let presented = vc?.presentedViewController { vc = presented }
                    return vc
                }
            }
            return nil
        }
    }
}
