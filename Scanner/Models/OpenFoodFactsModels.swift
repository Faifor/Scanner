
import Foundation

struct OFFProductResponse: Decodable {
    let status: Int?
    let product: OFFProduct?
}

struct OFFProduct: Decodable {
    let product_name: String?
    let brands: String?
    let ingredients_text: String?
    let nutriscore_grade: String?
    let nutrition_grades: String?
}
