
import Foundation

enum Endpoint {
    case product(barcode: String)

    var path: String {
        switch self {
        case .product(let barcode):
            return "/api/v0/product/\(barcode).json"
        }
    }
}
