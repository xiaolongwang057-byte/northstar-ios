import SwiftUI
import UIKit
import WebKit

@MainActor
struct ContentView: View {
    private enum Tab: Hashable { case research, watchlist, profile }
    @State private var tab: Tab = .research
    @StateObject private var model = WebViewModel()
    @State private var share: SharedPage?

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                research
                    .navigationTitle("研究")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                model.load(WebViewModel.home)
                            } label: {
                                Label("研究首页", systemImage: "house")
                            }
                        }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button {
                                if let url = model.webView.url { share = SharedPage(url: url) }
                            } label: {
                                Label("分享当前页面", systemImage: "square.and.arrow.up")
                            }
                            .disabled(model.isLoading || model.failed)
                        }
                    }
            }
            .tabItem { Label("研究", systemImage: "chart.line.uptrend.xyaxis") }
            .tag(Tab.research)

            WatchlistView { symbol in
                // Symbols are validated against the mobile site's route grammar.
                if let url = URL(string: "#/s/" + symbol, relativeTo: WebViewModel.home) {
                    openResearch(url.absoluteURL)
                }
            }
            .tabItem { Label("自选股", systemImage: "star") }
            .tag(Tab.watchlist)

            ProfileView(openPage: openResearch)
                .tabItem { Label("我的", systemImage: "person") }
                .tag(Tab.profile)
        }
        .sheet(item: $share) { page in
            ActivitySheet(url: page.url)
        }
    }

    private func openResearch(_ url: URL) {
        model.load(url)
        tab = .research
    }

    private var research: some View {
        ZStack(alignment: .top) {
            WebViewContainer(model: model)
                .accessibilityHidden(model.failed)
            if model.failed {
                VStack(spacing: 16) {
                    Image(systemName: "wifi.exclamationmark").font(.largeTitle)
                    Text("页面加载失败").font(.headline)
                    Text("请检查网络连接或稍后重试。离线时仍可管理自选股。")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("重试") { model.load(model.target) }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .systemBackground))
            } else if model.isLoading {
                ProgressView(value: model.progress).progressViewStyle(.linear)
            }
        }
    }
}

private struct SharedPage: Identifiable {
    let url: URL
    var id: URL { url }
}

private struct ActivitySheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

@MainActor
final class WebViewModel: ObservableObject {
    static let home = URL(string: "https://app.xuanduzhixuan.com/m/")!
    @Published var isLoading = true
    @Published var progress: Double = 0
    @Published var failed = false
    let webView: WKWebView
    var target = WebViewModel.home
    var pending: URL? = WebViewModel.home

    init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.websiteDataStore = .default()
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs
        webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = nil
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.alwaysBounceVertical = true
    }

    func load(_ url: URL) {
        target = url
        if webView.navigationDelegate == nil {
            pending = url
            return
        }
        pending = nil
        webView.load(URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData))
    }
}
