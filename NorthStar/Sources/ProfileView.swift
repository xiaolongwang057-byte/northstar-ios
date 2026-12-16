import Foundation
import SwiftUI
import UIKit
import WebKit

struct ProfileView: View {
    let openPage: (URL) -> Void
    @Environment(\.openURL) private var openURL
    @State private var confirmClear = false
    @State private var clearing = false
    @State private var cleared = false

    private var version: String {
        let info = Bundle.main.infoDictionary
        let release = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(release) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("设置") {
                    Button {
                        openURL(URL(string: UIApplication.openNotificationSettingsURLString)!) { accepted in
                            if !accepted { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                        }
                    } label: {
                        Label("通知设置", systemImage: "bell")
                    }
                    Button { confirmClear = true } label: {
                        Label(clearing ? "正在清空…" : "清空本地缓存", systemImage: "trash")
                    }
                    .disabled(clearing)
                    Button("注销账号", role: .destructive) {
                        openPage(URL(string: "https://app.xuanduzhixuan.com/app/account/delete")!)
                    }
                }
                Section("关于 NorthStar") {
                    LabeledContent("版本（构建号）", value: version)
                    NavigationLink("隐私政策") { PrivacyPolicyView() }
                    Link("鲁ICP备2026040780号", destination: URL(string: "https://beian.miit.gov.cn")!)
                }
            }
            .navigationTitle("我的")
            .confirmationDialog("清空网页缓存？", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("清空", role: .destructive) { clearCache() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("不会删除自选股或登录信息。")
            }
            .alert("网页缓存已清空", isPresented: $cleared) {
                Button("好", role: .cancel) {}
            }
        }
    }

    private func clearCache() {
        clearing = true
        URLCache.shared.removeAllCachedResponses()
        let types: Set<String> = [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache,
                                  WKWebsiteDataTypeOfflineWebApplicationCache, WKWebsiteDataTypeFetchCache]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) {
            clearing = false
            cleared = true
        }
    }
}
