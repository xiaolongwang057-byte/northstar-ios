import Foundation
import WebKit
import Combine

final class WebViewModel: ObservableObject {
    static let home = URL(string: "https://app.xuanduzhixuan.com/structure/s/aapl/")!
    static let loginPage = URL(string: "https://app.xuanduzhixuan.com/m/")!

    @Published var isLoading = true
    @Published var progress: Double = 0
    @Published var failed = false
    @Published var isHttp404 = false
    let webView: WKWebView
    var target: URL = WebViewModel.home
    private var pendingInitial: URL?
    private var blockerReady = false
    private var initialLoaded = false
    private var observations: [NSKeyValueObservation] = []

    init() {
        let config = WebSecurity.makeBaseConfiguration()
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1 NorthStarLab/2.1.0"
        wv.allowsBackForwardNavigationGestures = true
        wv.scrollView.alwaysBounceVertical = true
        self.webView = wv
        self.observations = [
            wv.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
                let loading = view.isLoading
                DispatchQueue.main.async { self?.isLoading = loading }
            },
            wv.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                let p = view.estimatedProgress
                DispatchQueue.main.async { self?.progress = p }
            }
        ]
        WebSecurity.installContentBlocker(on: wv) { [weak self] in
            self?.blockerReady = true
            self?.flushInitialIfReady()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self = self else { return }
            self.blockerReady = true
            self.flushInitialIfReady()
        }
    }

    func loadInitialIfNeeded() {
        if initialLoaded { return }
        pendingInitial = target
        flushInitialIfReady()
    }

    private func flushInitialIfReady() {
        guard !initialLoaded, blockerReady, let url = pendingInitial else { return }
        initialLoaded = true
        pendingInitial = nil
        target = url
        failed = false
        isHttp404 = false
        webView.load(URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData))
    }

    func load(_ url: URL) {
        target = url
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.failed = false
            self.isHttp404 = false
            self.webView.load(URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData))
        }
    }

    func reloadOrRetry() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.failed = false
            self.isHttp404 = false
            let req = URLRequest(url: self.target, cachePolicy: .reloadRevalidatingCacheData)
            self.webView.load(req)
        }
    }

    func markFailed(domain: String, code: Int) {
        DispatchQueue.main.async {
            // 忽略取消 (-999) 与 WebKit 策略拦截中断 (102)
            if domain == NSURLErrorDomain && code == NSURLErrorCancelled { return }
            if domain == "WebKitErrorDomain" && code == 102 { return }
            self.isLoading = false
            self.isHttp404 = (domain == "HTTP" && code == 404)
            self.failed = true
        }
    }

    func markFinishedSuccess() {
        DispatchQueue.main.async {
            self.failed = false
            self.isHttp404 = false
        }
    }
}
