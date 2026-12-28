import SwiftUI

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

@MainActor
struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var shareItem: ShareItem?

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            ResearchTab(model: appState.webModel, onShare: { url in shareItem = ShareItem(url: url) })
                .tabItem { Label(L10n.t("tab_research"), systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppState.Tab.research)

            WatchlistView { symbol in
                appState.openPublicStock(symbol)
            }
            .tabItem { Label(L10n.t("tab_watchlist"), systemImage: "star") }
            .tag(AppState.Tab.watchlist)

            ProfileView(
                onSignIn: {
                    appState.openSignIn()
                },
                onWebTokenSynced: { token, email in
                    syncWebLogin(token: token, email: email)
                }
            )
            .tabItem { Label(L10n.t("tab_profile"), systemImage: "person") }
            .tag(AppState.Tab.profile)
        }
        .sheet(item: $shareItem) { item in
            ActivitySheet(items: [item.url])
        }
    }
}

extension ContentView {
    private func syncWebLogin(token: String, email: String) {
        guard let tData = try? JSONSerialization.data(withJSONObject: [token]),
              let tRaw = String(data: tData, encoding: .utf8) else { return }
        let tEnc = String(tRaw.dropFirst().dropLast())
        guard let eData = try? JSONSerialization.data(withJSONObject: [email]),
              let eRaw = String(data: eData, encoding: .utf8) else { return }
        let eEnc = String(eRaw.dropFirst().dropLast())
        let js = """
        try {
          localStorage.setItem('ns_app_token', \(tEnc));
          localStorage.setItem('ns_app_email', \(eEnc));
          localStorage.setItem('ns_login_method', 'email');
        } catch (e) {}
        """
        appState.webModel.webView.evaluateJavaScript(js) { _, _ in
            DispatchQueue.main.async {
                appState.webModel.webView.reload()
            }
        }
    }
}

// B3: 独立子视图用 @ObservedObject 直接观察 WebViewModel，进度/重试/分享实时刷新
@MainActor
struct ResearchTab: View {
    @ObservedObject var model: WebViewModel
    let onShare: (URL) -> Void

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                WebViewContainer(model: model)
                if model.failed {
                    VStack(spacing: 16) {
                        Image(systemName: "wifi.exclamationmark").font(.system(size: 42)).foregroundStyle(.secondary)
                        Text(L10n.t("load_failed")).font(.headline)
                        Text(L10n.t("check_network"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        Button(L10n.t("retry")) { model.reloadOrRetry() }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(uiColor: .systemBackground))
                } else if model.isLoading {
                    ProgressView(value: model.progress)
                        .progressViewStyle(.linear)
                }
            }
            .navigationTitle(L10n.t("tab_research"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { model.load(WebViewModel.home) } label: {
                        Label(L10n.t("home"), systemImage: "house")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        onShare(model.webView.url ?? model.target)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(model.isLoading || model.failed)
                }
            }
        }
    }
}

struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
