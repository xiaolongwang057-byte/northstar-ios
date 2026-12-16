import SwiftUI
import WebKit
import UIKit

@MainActor
struct WebViewContainer: UIViewRepresentable {
    @ObservedObject var model: WebViewModel

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let wv = model.webView
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        context.coordinator.observeProgress(wv)
        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.refresh), for: .valueChanged)
        wv.scrollView.refreshControl = refresh
        if let pending = model.pending { model.load(pending) }
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let parent: WebViewContainer
        private var progressObservation: NSKeyValueObservation?

        init(_ parent: WebViewContainer) { self.parent = parent }

        func observeProgress(_ wv: WKWebView) {
            progressObservation = wv.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in
                    self?.parent.model.progress = webView.estimatedProgress
                }
            }
        }

        @objc func refresh() {
            let model = parent.model
            if model.webView.reload() == nil { model.load(model.target) }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.model.failed = false
            parent.model.isLoading = true
        }

        private func finishLoading(failed: Bool) {
            let model = parent.model
            model.webView.scrollView.refreshControl?.endRefreshing()
            model.isLoading = false
            model.failed = failed
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            finishLoading(failed: false)
        }

        private func handleFailure(_ error: Error) {
            let failure = error as NSError
            if failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled {
                if !parent.model.webView.isLoading { finishLoading(failed: parent.model.failed) }
                return
            }
            finishLoading(failed: true)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleFailure(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            handleFailure(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            if let url = webView.url { parent.model.target = url }
            finishLoading(failed: true)
        }

        func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if response.isForMainFrame, let http = response.response as? HTTPURLResponse,
               http.statusCode >= 400 {
                // Keep the original target: HTTP responses can omit the stock fragment.
                finishLoading(failed: true)
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }

        // External hosts (Play store, PayPal, docs, social) open in Safari,
        // keeping the app shell on our own domain.
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow); return
            }
            if url.scheme == "tel" || url.scheme == "mailto" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel); return
            }
            if let host = url.host,
               !host.hasSuffix("xuanduzhixuan.com"),
               navigationAction.navigationType == .linkActivated {
                UIApplication.shared.open(url)
                decisionHandler(.cancel); return
            }
            if navigationAction.targetFrame?.isMainFrame == true { parent.model.target = url }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            // target=_blank: open in same webview if ours, else externally
            if let url = navigationAction.request.url {
                if let host = url.host, host.hasSuffix("xuanduzhixuan.com") {
                    webView.load(URLRequest(url: url))
                } else {
                    UIApplication.shared.open(url)
                }
            }
            return nil
        }
    }
}
