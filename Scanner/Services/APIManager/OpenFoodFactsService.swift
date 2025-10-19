
import Foundation

protocol OpenFoodFactsServicing {
    func fetchProduct(barcode: String) async throws -> OFFProduct?
}

final class OpenFoodFactsService: OpenFoodFactsServicing {
    private let baseURL = URL(string: "https://world.openfoodfacts.org")

    func fetchProduct(barcode: String) async throws -> OFFProduct? {
        let endpoint = Endpoint.product(barcode: barcode)

        guard let baseURL else {
            throw URLError(.badURL)
        }

        let url = baseURL.appendingPathComponent(endpoint.path)

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(OFFProductResponse.self, from: data)
        guard (decoded.status ?? 0) == 1 else { return nil }
        return decoded.product
    }
}
