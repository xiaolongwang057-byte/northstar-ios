import SwiftUI
import WebKit
import LocalAuthentication

@MainActor
struct ProfileView: View {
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
                Section(L10n.t("notifications")) {
                    Toggle(L10n.t("daily_reminder"), isOn: Binding(
                        get: { notifyMgr.enabled },
                        set: { notifyMgr.setEnabled($0) }
                    ))
                    if notifyMgr.authorizationDenied {
                        Text(L10n.t("notifications"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(L10n.t("account")) {
                    Button { activeWebPage = EmbeddedPage(title: "Sign in / Account", url: WebViewModel.loginPage) } label: { Label("Sign in to NorthStar", systemImage: "person.crop.circle.badge.checkmark") }

                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label(L10n.t("delete_account"), systemImage: "person.crop.circle.badge.xmark")
                    }
                    Button { confirmClear = true } label: {
                        Label(L10n.t("clear_cache"), systemImage: "trash")
                    }
                } footer: {
                    Text(L10n.t("reader_notice"))
                }

                Section(L10n.t("about")) {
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
                }
            }
            .navigationTitle(L10n.t("tab_profile"))
            .onAppear { notifyMgr.syncState() }
            .sheet(item: $activeWebPage) { page in
                NavigationStack {
                    EmbeddedWebPage(url: page.url)
                        .navigationTitle(page.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(L10n.t("continue")) { activeWebPage = nil }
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
                Button(L10n.t("continue")) {
                    activeWebPage = EmbeddedPage(title: L10n.t("delete_account"), url: URL(string: "https://app.xuanduzhixuan.com/app/account/delete")!)
                }
            } message: {
                Text(L10n.t("bio_continue_web"))
            }
        }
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
                    if ok {
                        activeWebPage = EmbeddedPage(title: L10n.t("delete_account"), url: URL(string: "https://app.xuanduzhixuan.com/app/account/delete")!)
                    } else {
                        showBioAlert = true
                    }
                }
            }
        } else {
            activeWebPage = EmbeddedPage(title: L10n.t("delete_account"), url: URL(string: "https://app.xuanduzhixuan.com/app/account/delete")!)
        }
    }
}

struct EmbeddedPage: Identifiable {
    let id = UUID()
    let title: String
    let url: URL
}

@MainActor
struct EmbeddedWebPage: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> WKWebView {
        let wv = WKWebView(frame: .zero)
        wv.load(URLRequest(url: url))
        return wv
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
