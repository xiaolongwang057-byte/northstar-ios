import SwiftUI
import Combine

struct ResearchNoteItem: Identifiable, Codable {
    var symbol: String
    var note: String
    var id: String { symbol }
}

final class WatchlistStore: ObservableObject {
    @Published private(set) var items: [ResearchNoteItem] = []

    private let defaultsKey = "northstar.researchNotes.items.v3"

    init() { loadLocal() }

    func loadLocal() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let arr = try? JSONDecoder().decode([ResearchNoteItem].self, from: data) {
            items = arr
        } else {
            items = [
                ResearchNoteItem(symbol: "AAPL", note: "Daily structure watch"),
                ResearchNoteItem(symbol: "NVDA", note: "Track latest pivot zone"),
                ResearchNoteItem(symbol: "MSFT", note: "Weekly trend follow-up")
            ]
            persist()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    func add(_ symbol: String) {
        let s = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard isValidSymbol(s), !items.contains(where: { $0.symbol == s }) else { return }
        items.append(ResearchNoteItem(symbol: s, note: ""))
        persist()
    }

    func updateNote(for id: String, note: String) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].note = String(note.prefix(200))
        persist()
    }

    func delete(at offsets: IndexSet) {
        items.remove(atOffsets: offsets)
        persist()
    }

    func move(from source: IndexSet, to destination: Int) {
        items.move(fromOffsets: source, toOffset: destination)
        persist()
    }

    func isValidSymbol(_ s: String) -> Bool {
        return s.range(of: "^[A-Z][A-Z0-9.-]{0,9}$", options: .regularExpression) != nil
    }
}

@MainActor
struct WatchlistView: View {
    let openStock: (String) -> Void
    @StateObject private var store = WatchlistStore()
    @State private var adding = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if store.items.isEmpty {
                        Button { adding = true } label: {
                            Label(L10n.t("add_first"), systemImage: "star")
                        }
                    } else {
                        ForEach(store.items) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Button { openStock(item.symbol) } label: {
                                    HStack {
                                        Text(item.symbol)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Text("Structure Chart")
                                            .font(.caption)
                                            .foregroundStyle(Color.blue)
                                        Image(systemName: "arrow.up.right.square")
                                            .font(.caption)
                                            .foregroundStyle(Color.blue)
                                    }
                                }
                                TextField("Note (offline)", text: Binding(
                                    get: { item.note },
                                    set: { store.updateNote(for: item.id, note: $0) }
                                ))
                                .font(.caption)
                                .textFieldStyle(.plain)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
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
                    Button { adding = true } label: { Image(systemName: "plus") }
                }
            }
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
