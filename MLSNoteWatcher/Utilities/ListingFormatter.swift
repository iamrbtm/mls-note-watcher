import Foundation

enum ListingFormatter {
    static func notePlainText(for listing: PropertyListing, includeNewMarker: Bool) -> String {
        var lines: [String] = []
        let title = titleLine(for: listing, includeNewMarker: includeNewMarker)
        lines.append(title)
        lines.append("MLS \(listing.mlsNumber)")

        if let price = listing.listPrice, let formattedPrice = currencyFormatter.string(from: price as NSDecimalNumber) {
            lines.append(formattedPrice)
        }

        if let bedBath = bedBathLine(bedrooms: listing.bedrooms, bathrooms: listing.bathrooms) {
            lines.append(bedBath)
        }

        return lines.joined(separator: "\n")
    }

    private static func titleLine(for listing: PropertyListing, includeNewMarker: Bool) -> String {
        let address = listing.address?.trimmingCharacters(in: .whitespacesAndNewlines)
        let city = listing.city?.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = [address, city].compactMap { value in
            guard let value, !value.isEmpty else { return nil }
            return value
        }.joined(separator: " - ")

        let marker = includeNewMarker ? " NEW" : ""
        return "🏠\(marker) \(place.isEmpty ? "MLS \(listing.mlsNumber)" : place)"
    }

    private static func bedBathLine(bedrooms: Decimal?, bathrooms: Decimal?) -> String? {
        let bedText = bedrooms.map { "\(decimalText($0)) \(unit("bed", for: $0))" }
        let bathText = bathrooms.map { "\(decimalText($0)) \(unit("bath", for: $0))" }

        switch (bedText, bathText) {
        case let (bed?, bath?):
            return "\(bed) / \(bath)"
        case let (bed?, nil):
            return bed
        case let (nil, bath?):
            return bath
        case (nil, nil):
            return nil
        }
    }

    private static func decimalText(_ value: Decimal) -> String {
        let number = value as NSDecimalNumber
        let double = number.doubleValue
        if double.rounded() == double {
            return String(Int(double))
        }
        return number.stringValue
    }

    private static func unit(_ word: String, for value: Decimal) -> String {
        value == Decimal(1) ? word : word
    }

    private static let currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .currency
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        return formatter
    }()
}

