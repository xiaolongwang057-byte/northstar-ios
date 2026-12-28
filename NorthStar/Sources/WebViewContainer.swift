import SwiftUI
import WebKit
import UIKit

@MainActor
struct WebViewContainer: UIViewRepresentable {
    @ObservedObject var model: WebViewModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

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
        private let model: WebViewModel
        private var progressObservation: NSKeyValueObservation?

        init(model: WebViewModel) {
            self.model = model
            super.init()
        }

        func observeProgress(_ wv: WKWebView) {
            progressObservation = wv.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in
                    self?.model.progress = webView.estimatedProgress
                }
            }
        }

        @objc func refresh() {
            if model.webView.reload() == nil {
                model.load(model.target)
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            Task { @MainActor in
                model.failed = false
                model.isLoading = true
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { @MainActor in
                model.webView.scrollView.refreshControl?.endRefreshing()
                model.isLoading = false
                model.failed = false
            }
        }

        private func handleFailure(_ error: Error) {
            let failure = error as NSError
            Task { @MainActor in
                model.webView.scrollView.refreshControl?.endRefreshing()
                model.isLoading = false
                if failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled {
                    return
                }
                model.failed = true
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleFailure(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleFailure(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            Task { @MainActor in
                if let url = webView.url { model.target = url }
                model.failed = true
                model.isLoading = false
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let scheme = (url.scheme ?? "").lowercased()
            if scheme == "tel" || scheme == "mailto" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            let host = (url.host ?? "").lowercased()
            let isOurs = host == "xuanduzhixuan.com" || host.hasSuffix(".xuanduzhixuan.com")
            if isOurs {
                if navigationAction.targetFrame?.isMainFrame == true {
                    Task { @MainActor in self.model.target = url }
                }
                decisionHandler(.allow)
                return
            }
            // Non-owned hosts: never auto-open external payment pages from web links in Reader mode
            if host.contains("paypal.") {
                decisionHandler(.cancel)
                return
            }
            if navigationAction.navigationType == .linkActivated {
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
        }
    }
}
