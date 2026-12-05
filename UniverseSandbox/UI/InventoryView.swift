import SwiftUI
import UniverseCore

/// Virtualized 5,250,000-object catalog. Rows are generated on demand from (category, index).
struct InventoryView: View {
    @Bindable var model: AppModel
    @State private var category: CatalogCategory = .stars
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(CatalogCategory.allCases) { c in
                            Button { category = c } label: {
                                Text("\(c.emoji) \(c.title)")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(category == c ? Color.accentColor.opacity(0.4) : Color.white.opacity(0.08), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal).padding(.vertical, 8)
                }
                if query.isEmpty {
                    CatalogList(category: category) { model.beginSpawn($0) }
                        .id(category)
                } else {
                    let results = Catalog.search(query, in: nil)
                    if results.isEmpty {
                        ContentUnavailableView("No matches", systemImage: "magnifyingglass",
                                               description: Text("Try a real name (\"Betelgeuse\", \"TON 618\") or a designation like \"HD 4521\", \"Kepler-312 c\", \"#120000\"."))
                    } else {
                        List(results) { item in
                            CatalogRow(item: item).contentShape(Rectangle())
                                .onTapGesture { model.beginSpawn(item) }
                        }
                        .listStyle(.plain)
                    }
                }
            }
            .navigationTitle("Inventory · \(Catalog.totalCount.formatted()) objects")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search names or designations")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

private struct CatalogList: View {
    let category: CatalogCategory
    let onPick: (CatalogItem) -> Void

    var body: some View {
        List {
            Section {
                ForEach(0..<category.count, id: \.self) { i in
                    let item = Catalog.item(category, i)
                    CatalogRow(item: item).contentShape(Rectangle())
                        .onTapGesture { onPick(item) }
                }
            } header: {
                Text("\(category.count.formatted()) \(category.title.lowercased()) · tap one to arm the spawn brush")
            }
        }
        .listStyle(.plain)
    }
}

struct CatalogRow: View {
    let item: CatalogItem

    var body: some View {
        HStack(spacing: 12) {
            Text(item.kind.emoji).font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.body.weight(.semibold))
                Text(item.subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text("#\(item.index.formatted())").font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}
