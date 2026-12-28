import SwiftUI

@MainActor
struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var shareURL: URL?

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            NavigationStack {
                researchView
                    .navigationTitle(L10n.t("tab_research"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                appState.webModel.load(WebViewModel.home)
                            } label: {
                                Label(L10n.t("home"), systemImage: "house")
                            }
                        }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button {
                                shareURL = appState.webModel.webView.url ?? appState.webModel.target
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                            }
                            .disabled(appState.webModel.isLoading || appState.webModel.failed)
                        }
                    }
            }
            .tabItem { Label(L10n.t("tab_research"), systemImage: "chart.line.uptrend.xyaxis") }
            .tag(AppState.Tab.research)

            WatchlistView { symbol in
                appState.openSymbol(symbol)
            }
            .tabItem { Label(L10n.t("tab_watchlist"), systemImage: "star") }
            .tag(AppState.Tab.watchlist)

            ProfileView()
                .tabItem { Label(L10n.t("tab_profile"), systemImage: "person") }
                .tag(AppState.Tab.profile)
        }
        .sheet(item: $shareURL) { url in
            ActivitySheet(items: [url])
        }
    }

    private var researchView: some View {
        ZStack(alignment: .top) {
            WebViewContainer(model: appState.webModel)
            if appState.webModel.failed {
                VStack(spacing: 16) {
                    Image(systemName: "wifi.exclamationmark").font(.system(size: 42)).foregroundStyle(.secondary)
                    Text(L10n.t("load_failed")).font(.headline)
                    Text(L10n.t("check_network"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Button(L10n.t("retry")) { appState.webModel.load(appState.webModel.target) }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .systemBackground))
            } else if appState.webModel.isLoading {
                ProgressView(value: appState.webModel.progress)
                    .progressViewStyle(.linear)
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
