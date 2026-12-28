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
        context.coordinator.observeProgress(wv)
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: BaseWebNavDelegate, WKUIDelegate {
        private let model: WebViewModel
        private var progressObservation: NSKeyValueObservation?

        init(model: WebViewModel) {
            self.model = model
            super.init()
        }

        func observeProgress(_ wv: WKWebView) {
            progressObservation?.invalidate()
            progressObservation = wv.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                let p = view.estimatedProgress
                DispatchQueue.main.async { self?.model.progress = p }
            }
        }

        @objc func handleRefresh() {
            model.reloadOrRetry()
            if !model.failed { model.webView.scrollView.refreshControl?.endRefreshing() }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async { self.model.markStarted(targetURL: webView.url) }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                webView.scrollView.refreshControl?.endRefreshing()
                self.model.markFinished()
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                webView.scrollView.refreshControl?.endRefreshing()
                self.model.markFailed(code: (error as NSError).code)
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                webView.scrollView.refreshControl?.endRefreshing()
                self.model.markFailed(code: (error as NSError).code)
            }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            DispatchQueue.main.async {
                self.model.markFailed(code: -1)
            }
        }

        // M2: target="_blank" 链接在 App 内正常打开（外链走 Safari）
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                if navigationAction.targetFrame == nil {
                    DispatchQueue.main.async {
                        let host = (url.host ?? "").lowercased()
                        if host == "xuanduzhixuan.com" || host.hasSuffix(".xuanduzhixuan.com") {
                            webView.load(URLRequest(url: url))
                        } else if !host.contains("paypal.") {
                            UIApplication.shared.open(url)
                        }
                    }
                }
            }
            return nil
        }

        // M2: 支持网页 window.confirm（如画线删除确认）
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
