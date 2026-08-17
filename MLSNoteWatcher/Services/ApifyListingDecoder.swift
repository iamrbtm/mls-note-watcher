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
            throw ApifyListingDecodingError.invalidRealtracsURL(item.url ?? item.realtracsURLString ?? "")
        }

        return PropertyListing(
            mlsNumber: mlsNumber,
            listingID: item.listingID,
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
    let listingID: String?
    let address: String?
    let city: String?
    let state: String?
    let postalCode: String?
    let listPrice: Decimal?
    let bedrooms: Decimal?
    let bathrooms: Decimal?
    let url: String?
    let realtracsURLString: String?

    var normalizedMLSNumber: String? {
        mlsNumber
    }

    var realtracsURL: URL? {
        if let url, let parsed = URL(string: url) {
            return parsed
        }
        if let realtracsURLString, let parsed = URL(string: realtracsURLString) {
            return parsed
        }
        return nil
    }

    enum CodingKeys: String, CodingKey {
        case mlsNumber
        case listingID
        case address
        case city
        case state
        case postalCode
        case listPrice
        case bedrooms
        case bathrooms
        case url
        case realtracsURLString = "realtracsURL"
    }
}

