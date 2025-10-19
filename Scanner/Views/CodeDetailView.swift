
import SwiftUI
import CoreData

struct CodeDetailView: View {
    @ObservedObject var code: ScannedCode
    @Environment(\.managedObjectContext) private var ctx
    @State private var showShare = false
    @State private var tempName: String = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        Form {
            Section(header: Text("Общее")) {
                HStack {
                    Label(code.type == "qrcode" ? "QR-код" : "Штрих-код",
                          systemImage: code.type == "qrcode" ? "qrcode" : "barcode")
                    Spacer()
                    Text(Formatters.shortDate.string(from: code.date ?? Date()))
                        .foregroundColor(.secondary)
                }

                if let raw = code.rawValue, !raw.isEmpty {
                    LabeledContent("Значение") { Text(raw).textSelection(.enabled).foregroundColor(.secondary) }
                }

                if let name = code.productName, !name.isEmpty {
                    LabeledContent("Название") { Text(name) }
                }

                if let brand = code.brand, !brand.isEmpty {
                    LabeledContent("Бренд") { Text(brand) }
                }

                if let grade = code.nutriScore?.uppercased(), !grade.isEmpty {
                    LabeledContent("Nutri-Score") { Text(grade) }
                }

                if let url = code.url,
                   !url.isEmpty,
                   let link = URL(string: url) {
                    Link(destination: link) {
                        LabeledContent("Ссылка") {
                            Text("Открыть сайт")
                        }
                    }
                }
            }

            if let ingredients = code.ingredients, !ingredients.isEmpty {
                Section(header: Text("Ингредиенты")) {
                    Text(ingredients)
                        .font(.body)
                        .textSelection(.enabled)
                }
            }

            Section(header: Text("Название в списке")) {
                HStack {
                    TextField("Название", text: $tempName)
                        .disableAutocorrection(true)
                        .textInputAutocapitalization(.none)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit { saveAndDismissKeyboard() }

                    if nameFocused {
                        Button("Сохранить") {
                            saveAndDismissKeyboard()
                        }
                        .disabled(tempName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .onAppear {
                    tempName = code.displayName ?? ""
                }
            }
        }
        .navigationTitle(preferredTitle())
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showShare = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .sheet(isPresented: $showShare) {
            ActivityView(activityItems: [shareText()])
        }
    }

    private func preferredTitle() -> String {
        if let name = code.displayName, !name.isEmpty {
            return name
        } else if let product = code.productName, !product.isEmpty {
            return product
        } else if let raw = code.rawValue, !raw.isEmpty {
            return raw
        } else {
            return "Без названия"
        }
    }

    private func saveAndDismissKeyboard() {
        let trimmed = tempName.trimmingCharacters(in: .whitespacesAndNewlines)
        code.displayName = trimmed.isEmpty ? nil : trimmed

        do {
            if ctx.hasChanges {
                try ctx.save()
            }
        } catch {
            print("Ошибка сохранения Core Data: \(error.localizedDescription)")
        }
        nameFocused = false
    }

    private func shareText() -> String {
        var lines: [String] = []
        lines.append("Тип: \(code.type == "qrcode" ? "QR" : "Штрих-код")")

        let n = preferredTitle()
        if !n.isEmpty {
            lines.append("Название: \(n)")
        }
        if let brand = code.brand, !brand.isEmpty {
            lines.append("Бренд: \(brand)")
        }
        if let grade = code.nutriScore, !grade.isEmpty {
            lines.append("Nutri-Score: \(grade.uppercased())")
        }
        if let ing = code.ingredients, !ing.isEmpty {
            lines.append("Ингредиенты: \(ing)")
        }
        if let url = code.url, !url.isEmpty {
            lines.append("URL: \(url)")
        }
        if let raw = code.rawValue {
            lines.append("Значение кода: \(raw)")
        }
        return lines.joined(separator: "\n\n")
    }
}
