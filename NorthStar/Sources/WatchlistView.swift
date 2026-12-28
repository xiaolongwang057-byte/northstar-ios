import SwiftUI
import Combine

struct WatchlistItem: Identifiable, Codable {
    let symbol: String
    var id: String { symbol }
}

struct CachedQuote: Codable {
    let symbol: String
    let price: Double
    let prevClose: Double?
    let changePct: Double?
    let quoteTs: String?
    let updatedAt: TimeInterval
}

private struct QuoteResponse: Codable {
    let code: Int?
    let data: QuoteData?
}
private struct QuoteData: Codable {
    let symbol: String?
    let price: Double?
    let prev_close: Double?
    let change_pct: Double?
    let ts: String?
}

@MainActor
final class WatchlistStore: ObservableObject {
    @Published private(set) var items: [WatchlistItem] = []
    @Published private(set) var quotes: [String: CachedQuote] = [:]
    @Published var isRefreshing = false
    @Published var lastOnline = true

    private let defaultsKey = "northstar.watchlist.symbols.v2"
    private let cacheFileURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("northstar_watchlist_quotes.json")
    }()

    init() { loadLocal() }

    func loadLocal() {
        if let arr = UserDefaults.standard.stringArray(forKey: defaultsKey) {
            items = arr.map { WatchlistItem(symbol: $0) }
        } else {
            items = [WatchlistItem(symbol: "AAPL"), WatchlistItem(symbol: "NVDA"), WatchlistItem(symbol: "MSFT")]
            persistItems()
        }
        if let data = try? Data(contentsOf: cacheFileURL),
           let cached = try? JSONDecoder().decode([String: CachedQuote].self, from: data) {
            quotes = cached
        }
    }

    private func persistItems() {
        UserDefaults.standard.set(items.map { $0.symbol }, forKey: defaultsKey)
    }

    private func persistQuotes() {
        if let data = try? JSONEncoder().encode(quotes) {
            try? data.write(to: cacheFileURL, options: [.atomic])
        }
    }

    func add(_ symbol: String) {
        let s = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard isValidSymbol(s), !items.contains(where: { $0.symbol == s }) else { return }
        items.append(WatchlistItem(symbol: s))
        persistItems()
        Task { await refresh() }
    }

    func delete(at offsets: IndexSet) {
        items.remove(atOffsets: offsets)
        persistItems()
    }

    func move(from source: IndexSet, to destination: Int) {
        items.move(fromOffsets: source, toOffset: destination)
        persistItems()
    }

    func isValidSymbol(_ s: String) -> Bool {
        return s.range(of: "^[A-Z][A-Z0-9.-]{0,9}$", options: .regularExpression) != nil
    }

    func refresh() async {
        if items.isEmpty || isRefreshing { return }
        isRefreshing = true
        defer { isRefreshing = false }
        var gotAny = false
        for item in items {
            guard let url = URL(string: "https://app.xuanduzhixuan.com/api/quote?symbol=\(item.symbol)") else { continue }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { continue }
                if let qr = try? JSONDecoder().decode(QuoteResponse.self, from: data),
                   qr.code == 0, let qd = qr.data, let price = qd.price {
                    quotes[item.symbol] = CachedQuote(
                        symbol: item.symbol, price: price, prevClose: qd.prev_close,
                        changePct: qd.change_pct, quoteTs: qd.ts,
                        updatedAt: Date().timeIntervalSince1970
                    )
                    gotAny = true
                }
            } catch {}
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
        lastOnline = gotAny
        if gotAny { persistQuotes() }
    }
}

@MainActor
struct WatchlistView: View {
    let openStock: (String) -> Void
    @StateObject private var store = WatchlistStore()
    @State private var adding = false

    private static let tsFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let tsFormatterPlain: ISO8601DateFormatter = ISO8601DateFormatter()

    private func quoteTimeLabel(_ q: CachedQuote) -> String {
        if let ts = q.quoteTs {
            let norm = ts.replacingOccurrences(of: "(\\.\\d{3})\\d+", with: "$1", options: .regularExpression)
            let d = Self.tsFormatter.date(from: norm) ?? Self.tsFormatterPlain.date(from: norm)
            if let d = d {
                let df = DateFormatter()
                df.dateFormat = "MM-dd HH:mm"
                df.timeZone = TimeZone(identifier: "UTC")
                return "Quote " + df.string(from: d) + " UTC"
            }
        }
        let df = DateFormatter()
        df.dateFormat = "MM-dd HH:mm"
        return "Fetched " + df.string(from: Date(timeIntervalSince1970: q.updatedAt))
    }

    var body: some View {
        NavigationStack {
            List {
                if !store.lastOnline {
                    Section {
                        Label(L10n.t("offline_note"), systemImage: "wifi.slash")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }
                Section {
                    if store.items.isEmpty {
                        Button { adding = true } label: {
                            Label(L10n.t("add_first"), systemImage: "star")
                        }
                    } else {
                        ForEach(store.items) { item in
                            Button { openStock(item.symbol) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.symbol).font(.headline)
                                        if let q = store.quotes[item.symbol] {
                                            Text(quoteTimeLabel(q)).font(.caption2).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if let q = store.quotes[item.symbol] {
                                        VStack(alignment: .trailing, spacing: 4) {
                                            Text(String(format: "$%.2f", q.price)).font(.system(.headline, design: .rounded))
                                            if let pct = q.changePct {
                                                Text(String(format: "%+.2f%%", pct))
                                                    .font(.caption.bold())
                                                    .foregroundStyle(pct >= 0 ? Color.green : Color.red)
                                            }
                                        }
                                    } else {
                                        Text("—").foregroundStyle(.secondary)
                                    }
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary).padding(.leading, 6)
                                }
                            }
                        }
                        .onDelete(perform: store.delete)
                        .onMove(perform: store.move)
                    }
                } footer: {
                    Text(L10n.t("watchlist_footer"))
                }
            }
            .navigationTitle(L10n.t("tab_watchlist"))
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !store.items.isEmpty { EditButton() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack {
                        Button { Task { await store.refresh() } } label: {
                            if store.isRefreshing { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                        }
                        .disabled(store.isRefreshing)
                        Button { adding = true } label: { Image(systemName: "plus") }
                    }
                }
            }
            .refreshable { await store.refresh() }
            .task { await store.refresh() }
            .sheet(isPresented: $adding) { AddSymbolSheet(store: store, isPresented: $adding) }
        }
    }
}

@MainActor
private struct AddSymbolSheet: View {
    @ObservedObject var store: WatchlistStore
    @Binding var isPresented: Bool
    @State private var code = ""

    private var symbol: String { code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
    private var valid: Bool { store.isValidSymbol(symbol) }
    private var duplicate: Bool { store.items.contains { $0.symbol == symbol } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L10n.t("symbol_hint"), text: $code)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                } footer: {
                    if duplicate { Text(L10n.t("already_added")).foregroundStyle(.orange) }
                    else if !symbol.isEmpty && !valid { Text(L10n.t("invalid_symbol")) }
                    else { Text(L10n.t("watchlist_footer")) }
                }
            }
            .navigationTitle(L10n.t("add_symbol"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L10n.t("cancel")) { isPresented = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("add")) { store.add(symbol); isPresented = false }
                        .disabled(!valid || duplicate)
                }
            }
        }
    }
}
