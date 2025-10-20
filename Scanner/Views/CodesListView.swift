import SwiftUI
import CoreData

struct CodesListView: View {
    @StateObject private var vm = CodesListViewModel()
    @State private var searchText = ""

    @FetchRequest(
        entity: ScannedCode.entity(),
        sortDescriptors: [NSSortDescriptor(key: "date", ascending: false)]
    ) private var items: FetchedResults<ScannedCode>

    var body: some View {
        NavigationStack {
            Group {
                if filteredItems.isEmpty {
                    VStack(spacing: 20) {
                        Image(systemName: "cart")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 64, height: 64)
                            .foregroundColor(.secondary)
                        Text("Пока товаров нет")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGroupedBackground))
                } else {
                    List {
                        ForEach(filteredItems, id: \.objectID) { item in
                            NavigationLink {
                                CodeDetailView(code: item)
                            } label: {
                                CodeRow(item: item)
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    vm.delete(item)
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("История")
        }
        .searchable(text: $searchText)
    }

    private var filteredItems: [ScannedCode] {
        guard !searchText.isEmpty else { return Array(items) }
        let text = searchText.lowercased()
        return items.filter {
            [$0.displayName, $0.productName, $0.rawValue].compactMap { $0?.lowercased() }.contains { $0.contains(text) }
        }
    }
}

private struct CodeRow: View {
    @ObservedObject var item: ScannedCode

    var body: some View {
        HStack {
            Image(systemName: item.type == "qrcode" ? "qrcode" : "barcode")
                .foregroundStyle(.secondary)

            VStack(alignment: .leading) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)

                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if let date = item.date {
                Text(Formatters.shortDate.string(from: date))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var title: String {
        item.displayName?.nilIfEmpty
        ?? item.productName?.nilIfEmpty
        ?? item.rawValue?.nilIfEmpty
        ?? "Без названия"
    }

    private var subtitle: String {
        var parts: [String] = []
        if let brand = item.brand?.nilIfEmpty { parts.append(brand) }
        if let grade = item.nutriScore?.uppercased().nilIfEmpty { parts.append(grade) }
        if item.type == "qrcode", let url = item.url?.nilIfEmpty { parts.append(url) }
        return parts.isEmpty ? (item.type == "qrcode" ? "QR-код" : "") : parts.joined(separator: " • ")
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
