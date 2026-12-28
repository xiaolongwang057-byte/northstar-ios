import SwiftUI
import WebKit
import LocalAuthentication

@MainActor
struct ProfileView: View {
    let onSignIn: () -> Void
    var onWebTokenSynced: ((String, String) -> Void)? = nil
    @State private var showMembership = false
    @StateObject private var notifyMgr = NotificationManager.shared
    @State private var confirmClear = false
    @State private var confirmDelete = false
    @State private var showClearedAlert = false
    @State private var showBioAlert = false
    @State private var activeWebPage: EmbeddedPage?

    private var versionString: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "—"
        let b = info?["CFBundleVersion"] as? String ?? "—"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(L10n.t("daily_reminder"), isOn: Binding(
                        get: { notifyMgr.enabled },
                        set: { notifyMgr.setEnabled($0) }
                    ))
                    if notifyMgr.authorizationDenied {
                        Text(L10n.t("notify_denied"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(L10n.t("notifications"))
                }

                Section {
                    Button {
                        showMembership = true
                    } label: {
                        HStack {
                            Label("Membership", systemImage: "crown.fill")
                            Spacer()
                            Text("Pro")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.teal.opacity(0.18))
                                .foregroundStyle(.teal)
                                .clipShape(Capsule())
                        }
                    }
                } header: {
                    Text("NorthStar Pro")
                }

                Section {
                    Button(action: onSignIn) {
                        Label(L10n.t("sign_in"), systemImage: "person.crop.circle.badge.checkmark")
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label(L10n.t("delete_account"), systemImage: "person.crop.circle.badge.xmark")
                    }
                    Button { confirmClear = true } label: {
                        Label(L10n.t("clear_cache"), systemImage: "trash")
                    }
                } header: {
                    Text(L10n.t("account"))
                } footer: {
                    Text(L10n.t("research_disclaimer"))
                }

                Section {
                    LabeledContent(L10n.t("version"), value: versionString)
                    Button {
                        activeWebPage = EmbeddedPage(title: L10n.t("privacy_policy"), url: URL(string: "https://app.xuanduzhixuan.com/privacy")!)
                    } label: {
                        Label(L10n.t("privacy_policy"), systemImage: "hand.raised")
                    }
                    Button {
                        activeWebPage = EmbeddedPage(title: L10n.t("terms"), url: URL(string: "https://app.xuanduzhixuan.com/terms")!)
                    } label: {
                        Label(L10n.t("terms"), systemImage: "doc.text")
                    }
                    Link(destination: URL(string: "mailto:support@xuanduzhixuan.com")!) {
                        Label(L10n.t("support"), systemImage: "envelope")
                    }
                } header: {
                    Text(L10n.t("about"))
                }
            }
            .navigationTitle(L10n.t("tab_profile"))
            .onAppear { notifyMgr.syncState() }
            .sheet(isPresented: $showMembership) {
                IAPPaywallView(
                    onSyncWebLogin: { token, email in
                        onWebTokenSynced?(token, email)
                    },
                    onOpenLoginPage: {
                        showMembership = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            onSignIn()
                        }
                    }
                )
            }
            .sheet(item: $activeWebPage) { page in
                NavigationStack {
                    EmbeddedWebPage(url: page.url)
                        .navigationTitle(page.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(L10n.t("done")) { activeWebPage = nil }
                            }
                        }
                }
            }
            .confirmationDialog(L10n.t("clear_cache"), isPresented: $confirmClear, titleVisibility: .visible) {
                Button(L10n.t("clear_cache"), role: .destructive) { clearCache() }
                Button(L10n.t("cancel"), role: .cancel) {}
            }
            .alert(L10n.t("clear_cache"), isPresented: $showClearedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(L10n.t("cache_cleared"))
            }
            .alert(L10n.t("delete_confirm_title"), isPresented: $confirmDelete) {
                Button(L10n.t("cancel"), role: .cancel) {}
                Button(L10n.t("continue"), role: .destructive) { verifyBiometricThenDelete() }
            } message: {
                Text(L10n.t("delete_confirm_msg"))
            }
            .alert(L10n.t("bio_failed"), isPresented: $showBioAlert) {
                Button(L10n.t("cancel"), role: .cancel) {}
                Button(L10n.t("continue")) { openDeletePage() }
            } message: {
                Text(L10n.t("bio_continue_web"))
            }
        }
    }

    private func openDeletePage() {
        activeWebPage = EmbeddedPage(title: L10n.t("delete_account"), url: URL(string: "https://app.xuanduzhixuan.com/app/account/delete")!)
    }

    private func clearCache() {
        URLCache.shared.removeAllCachedResponses()
        let types: Set<String> = [
            WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeOfflineWebApplicationCache, WKWebsiteDataTypeFetchCache
        ]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {
            DispatchQueue.main.async { showClearedAlert = true }
        }
    }

    private func verifyBiometricThenDelete() {
        let ctx = LAContext()
        var err: NSError?
        let policy: LAPolicy = .deviceOwnerAuthentication
        if ctx.canEvaluatePolicy(policy, error: &err) {
            ctx.evaluatePolicy(policy, localizedReason: L10n.t("faceid_reason")) { ok, _ in
                DispatchQueue.main.async {
                    if ok { openDeletePage() } else { showBioAlert = true }
                }
            }
        } else {
            openDeletePage()
        }
    }
}

struct EmbeddedPage: Identifiable {
    let id = UUID()
    let title: String
    let url: URL
}

struct EmbeddedWebPage: UIViewRepresentable {
    let url: URL
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WebSecurity.makeBaseConfiguration()
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1 NorthStarLab/2.1.0"
        wv.navigationDelegate = context.coordinator
        WebSecurity.installContentBlocker(on: wv)
        wv.load(URLRequest(url: url))
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(WebNavPolicy.decide(url: navigationAction.request.url,
                                                navigationType: navigationAction.navigationType,
                                                isMainFrame: navigationAction.targetFrame?.isMainFrame == true))
        }
    }
}
