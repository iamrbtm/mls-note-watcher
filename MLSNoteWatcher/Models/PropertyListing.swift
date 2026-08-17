import Foundation

struct PropertyListing: Identifiable, Equatable, Sendable {
    var id: String { mlsNumber }

    let mlsNumber: String
    let listingID: String?
    let address: String?
    let city: String?
    let state: String?
    let postalCode: String?
    let listPrice: Decimal?
    let bedrooms: Decimal?
    let bathrooms: Decimal?
    let realtracsURL: URL
}

extension PropertyListing {
    static func fixture(
        mlsNumber: String = "3260120",
        listingID: String? = "7353146",
        address: String? = "2789 Highway 12 N",
        city: String? = "Chapmansboro",
        state: String? = "TN",
        postalCode: String? = "37035",
        listPrice: Decimal? = Decimal(349900),
        bedrooms: Decimal? = Decimal(4),
        bathrooms: Decimal? = Decimal(3),
        realtracsURL: URL = URL(string: "https://www.realtracs.com/listings/7353146")!
    ) -> PropertyListing {
        PropertyListing(
            mlsNumber: mlsNumber,
            listingID: listingID,
            address: address,
            city: city,
            state: state,
            postalCode: postalCode,
            listPrice: listPrice,
            bedrooms: bedrooms,
            bathrooms: bathrooms,
            realtracsURL: realtracsURL
        )
    }
}
