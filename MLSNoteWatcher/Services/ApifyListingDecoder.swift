import Foundation

enum ApifyListingDecodingError: Error, Equatable {
    case invalidRealtracsURL(String)
}

enum ApifyListingDecoder {
    static func decodeExactListing(from data: Data, mlsNumber: String) throws -> PropertyListing? {
        let decoder = JSONDecoder()
        let items = try decoder.decode([ApifyListingDTO].self, from: data)

        guard let item = items.first(where: { $0.normalizedMLSNumber == mlsNumber }) else {
            return nil
        }

        guard let url = item.realtracsURL, isValidRealtracsListingURL(url) else {
            throw ApifyListingDecodingError.invalidRealtracsURL(item.url ?? "")
        }

        return PropertyListing(
            mlsNumber: mlsNumber,
            listingID: item.listingID.map(String.init),
            address: item.address,
            city: item.city,
            state: item.state,
            postalCode: item.postalCode,
            listPrice: item.listPrice,
            bedrooms: item.bedrooms,
            bathrooms: item.bathrooms,
            realtracsURL: url
        )
    }

    private static func isValidRealtracsListingURL(_ url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return false
        }
        guard components.scheme == "https" else { return false }
        guard components.host == "www.realtracs.com" || components.host == "realtracs.com" else {
            return false
        }

        let pathComponents = components.path.split(separator: "/").map(String.init)
        guard pathComponents.count == 2 else { return false }
        guard pathComponents[0] == "listings" else { return false }
        return pathComponents[1].allSatisfy(\.isNumber) && !pathComponents[1].isEmpty
    }
}

private struct ApifyListingDTO: Decodable {
    let mlsNumber: String?
    let listingID: Int?
    let address: String?
    let addressLine2: String?
    let listPrice: Decimal?
    let bedrooms: Decimal?
    let bathrooms: Decimal?
    let url: String?

    var normalizedMLSNumber: String? {
        mlsNumber
    }

    var realtracsURL: URL? {
        guard let url, let parsed = URL(string: url) else { return nil }
        return parsed
    }

    var city: String? {
        guard let addressLine2 else { return nil }
        let parts = addressLine2.components(separatedBy: ",")
        guard parts.count >= 2 else { return nil }
        return parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var state: String? {
        guard let addressLine2 else { return nil }
        let parts = addressLine2.components(separatedBy: ",")
        guard parts.count >= 2 else { return nil }
        let tail = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        let tokens = tail.components(separatedBy: .whitespaces)
        return tokens.first.flatMap { $0.isEmpty ? nil : $0 }
    }

    var postalCode: String? {
        guard let addressLine2 else { return nil }
        let tokens = addressLine2.components(separatedBy: .whitespaces)
        return tokens.last.flatMap { $0.isEmpty ? nil : $0 }
    }

    enum CodingKeys: String, CodingKey {
        case mlsNumber = "mls_number"
        case listingID = "listing_id"
        case address
        case addressLine2 = "address_line2"
        case listPrice = "list_price"
        case bedrooms = "beds"
        case bathrooms = "baths"
        case url
    }
}

