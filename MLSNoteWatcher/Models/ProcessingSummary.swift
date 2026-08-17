import Foundation

struct ProcessingSummary: Equatable, Sendable {
    var added: Int = 0
    var existing: Int = 0
    var unresolved: Int = 0
    var failed: Int = 0
}
