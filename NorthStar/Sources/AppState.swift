import SwiftUI
import Combine

@MainActor
final class AppState: ObservableObject {
    enum Tab: Hashable { case research, watchlist, profile }
    @Published var selectedTab: Tab = .research
    let webModel = WebViewModel()

    func openResearch(url: URL) {
        webModel.load(url)
        selectedTab = .research
    }

    func openPublicStock(_ symbol: String) {
        let s = symbol.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().replacingOccurrences(of: ".", with: "-")
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-"))
        guard !s.isEmpty, s.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return }
        if let url = URL(string: "https://app.xuanduzhixuan.com/structure/s/\(s)/") {
            openResearch(url: url)
        }
    }

    func openSignIn() {
        if let url = URL(string: "https://app.xuanduzhixuan.com/m/#/login") {
            openResearch(url: url)
        }
    }
}
