
import Foundation
import AVFoundation
import CoreData
import Combine

@MainActor
final class ScannerViewModel: ObservableObject {
    enum ScanType: String { case barcode, qrcode }

    @Published var torchOn = false
    @Published var showAlert = false
    @Published var alertMessage = ""
    @Published var navigateToDetails: ScannedCode?

    private let offService: OpenFoodFactsServicing
    private let store: CoreDataStore

    init(offService: OpenFoodFactsServicing = OpenFoodFactsService(),
         store: CoreDataStore = .shared) {
        self.offService = offService
        self.store = store
    }

    func handleFound(code: String, type: AVMetadataObject.ObjectType) {
        Task { await process(code: code, type: type) }
    }

    private func process(code: String, type: AVMetadataObject.ObjectType) async {
        do {
            let scanType = determineScanType(for: code, type: type)

            if let existing = try store.fetchCode(rawValue: code, type: scanType.rawValue) {
                navigateToDetails = existing
                return
            }

            let ctx = store.context
            let entity = ScannedCode(context: ctx)
            entity.id = UUID()
            entity.rawValue = code
            entity.type = scanType.rawValue
            entity.date = Date()
            if scanType == .qrcode, let url = validHttpUrl(from: code) { entity.url = url }
            try store.save()
            navigateToDetails = entity

            if let barcode = extractBarcode(from: code) {
                let product = try await offService.fetchProduct(barcode: barcode)
                guard let product else { return }
                entity.productName = product.product_name
                entity.brand = product.brands
                entity.ingredients = product.ingredients_text
                entity.nutriScore = product.nutriscore_grade ?? product.nutrition_grades
                try store.save()
            }
        } catch {
            alert("Ошибка: \(error.localizedDescription)")
        }
    }

    func permissionDenied() {
        alert("Доступ к камере запрещён. Перейдите в Настройки, чтобы разрешить.")
    }

    func alert(_ message: String) {
        alertMessage = message
        showAlert = true
    }
}

private extension ScannerViewModel {
    func determineScanType(for code: String, type: AVMetadataObject.ObjectType) -> ScanType {
        let twoDTypes: Set<AVMetadataObject.ObjectType> = [.qr, .dataMatrix, .aztec, .pdf417]
        let isHttp = validHttpUrl(from: code) != nil
        let isDigits = !code.isEmpty && code.allSatisfy { $0.isNumber }

        if twoDTypes.contains(type) || isHttp || !isDigits {
            return .qrcode
        } else {
            return .barcode
        }
    }

    func validHttpUrl(from string: String) -> String? {
        guard let url = URL(string: string),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme)
        else { return nil }
        return string
    }

    func extractBarcode(from value: String) -> String? {
        let gsChar = Character(UnicodeScalar(29))
        let normalized = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: String(gsChar), with: "/")

        if normalized.allSatisfy({ $0.isNumber }),
           isValidEANLength(normalized.count) {
            return normalized
        }

        guard let url = URL(string: normalized) else {
            return bestDigitRun(in: normalized)
        }

        if let q = url.query?.lowercased(),
           let gtin = firstMatch(in: q, pattern: "(?:^|[&])(gtin|ean|barcode)=([0-9]{8}|[0-9]{12,14})(?:&|$)") {
            return gtin
        }

        if let path = URLComponents(url: url, resolvingAgainstBaseURL: false)?.path.lowercased(),
           let gtin = firstMatch(in: path, pattern: "/01/([0-9]{8}|[0-9]{12,14})") {
            return gtin
        }

        if let gtin = firstMatch(in: normalized, pattern: "\\(01\\)\\s*([0-9]{12,14})") {
            return gtin
        }
        if let gtin = firstMatch(in: normalized, pattern: "(?:^|\\D)01([0-9]{12,14})(?:\\D|$)") {
            return gtin
        }

        return bestDigitRun(in: normalized)
    }

    func isValidEANLength(_ len: Int) -> Bool {
        [8, 12, 13, 14].contains(len)
    }

    func firstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let m = regex.firstMatch(in: text, range: range) else { return nil }

        for i in stride(from: m.numberOfRanges - 1, through: 1, by: -1) {
            if let r = Range(m.range(at: i), in: text) {
                let candidate = String(text[r])
                if isValidEANLength(candidate.count) { return candidate }
            }
        }
        return nil
    }

    func bestDigitRun(in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "[0-9]{8,14}") else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, range: range)

        return matches.compactMap { m -> String? in
            guard let r = Range(m.range, in: text) else { return nil }
            let s = String(text[r])
            return isValidEANLength(s.count) ? s : nil
        }
        .sorted { scoreLength($0.count) > scoreLength($1.count) }
        .first
    }

    func scoreLength(_ len: Int) -> Int {
        switch len {
        case 14: return 4
        case 13: return 3
        case 12: return 2
        case 8:  return 1
        default: return 0
        }
    }
}
