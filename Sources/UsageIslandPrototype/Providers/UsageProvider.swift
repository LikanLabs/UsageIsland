import Foundation

public protocol UsageProvider: Sendable {
    var id: ProviderID { get }
    func fetchUsage() async throws -> UsageSnapshot
    /// When asking again can bring a newer reading, for a provider that is
    /// read less often than the app refreshes; nil when it is now.
    func nextReadingDate() async -> Date?
}

public extension UsageProvider {
    func nextReadingDate() async -> Date? { nil }
}
