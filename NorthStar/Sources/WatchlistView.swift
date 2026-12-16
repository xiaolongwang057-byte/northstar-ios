import Foundation
import SwiftUI

private struct Stock: Identifiable, Codable {
    let symbol: String
    let name: String
    var id: String { symbol }
}

private final class Watchlist: ObservableObject {
    private static let key = "northstar.localWatchlist"
    @Published private(set) var stocks: [Stock] {
        didSet {
            if let data = try? JSONEncoder().encode(stocks) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
        }
    }

    init() {
        let data = UserDefaults.standard.data(forKey: Self.key) ?? Data()
        stocks = (try? JSONDecoder().decode([Stock].self, from: data)) ?? []
    }

    func add(_ stock: Stock) { stocks.append(stock) }
    func delete(_ stock: Stock) { stocks.removeAll { $0.id == stock.id } }
    func moveToTop(_ stock: Stock) {
        stocks = [stock] + stocks.filter { $0.id != stock.id }
    }
}

struct WatchlistView: View {
    let openStock: (String) -> Void
    @StateObject private var list = Watchlist()
    @State private var adding = false

    var body: some View {
        NavigationStack {
            List {
                if list.stocks.isEmpty {
                    Button { adding = true } label: {
                        Label("添加第一只自选股", systemImage: "star")
                    }
                } else {
                    Section {
                        ForEach(list.stocks) { stock in
                            Button { openStock(stock.symbol) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(stock.symbol).font(.headline)
                                        Text(stock.name).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("删除", role: .destructive) { list.delete(stock) }
                                Button("置顶") { list.moveToTop(stock) }.tint(.blue)
                            }
                        }
                    } footer: {
                        Text("仅保存在本机。左滑可置顶或删除，点击查看在线研究。")
                    }
                }
            }
            .navigationTitle("自选股")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { adding = true } label: {
                        Label("添加自选股", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $adding) { AddStockView(list: list) }
        }
    }
}

private struct AddStockView: View {
    @ObservedObject var list: Watchlist
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var name = ""

    private var symbol: String { code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool {
        symbol.range(of: "^[A-Z][A-Z0-9.-]{0,9}$", options: .regularExpression) != nil
    }
    private var duplicate: Bool { list.stocks.contains { $0.symbol == symbol } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("股票代码，如 AAPL", text: $code)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("股票名称，如苹果公司", text: $name)
                } footer: {
                    if duplicate {
                        Text("该代码已在自选股中。")
                    } else if !symbol.isEmpty && !valid {
                        Text("代码以英文字母开头，可含数字、点和短横线，最多 10 位。")
                    } else {
                        Text("名称由你填写，离线时也能添加和查看。")
                    }
                }
            }
            .navigationTitle("添加自选股")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") {
                        list.add(Stock(symbol: symbol, name: trimmedName))
                        dismiss()
                    }
                    .disabled(!valid || duplicate || trimmedName.isEmpty)
                }
            }
        }
    }
}
