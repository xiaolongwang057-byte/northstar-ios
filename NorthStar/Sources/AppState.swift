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

    func openSymbol(_ symbol: String) {
        if let url = URL(string: "https://app.xuanduzhixuan.com/m/#/s/\(symbol)") {
            openResearch(url: url)
        }
    }
}
