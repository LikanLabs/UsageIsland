import Combine
import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, spanish, english
    var id: String { rawValue }
}

enum EdgePosition: String, CaseIterable, Identifiable {
    case left, right, top
    var id: String { rawValue }
}

@MainActor
final class AppPreferences: ObservableObject {
    static let shared = AppPreferences()
    static let scaleRange = 0.75...1.5
    private let defaults: UserDefaults

    @Published var scale: Double {
        didSet {
            let valid = Self.validScale(scale)
            if scale != valid { scale = valid }
            defaults.set(valid, forKey: "appearance.scale")
        }
    }
    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: "appearance.language") }
    }
    @Published var position: EdgePosition {
        didSet { defaults.set(position.rawValue, forKey: "appearance.position") }
    }
    /// Where a side pill sits along its edge, from 0 at the bottom to 1 at
    /// the top; it starts centered and moves when the pill is dragged.
    @Published var verticalPosition: Double {
        didSet {
            let valid = Self.validVerticalPosition(verticalPosition)
            if verticalPosition != valid { verticalPosition = valid }
            defaults.set(valid, forKey: "appearance.verticalPosition")
        }
    }
    @Published var autoHide: Bool {
        didSet { defaults.set(autoHide, forKey: "appearance.autoHide") }
    }
    @Published var showsConsumedPercent: Bool {
        didSet { defaults.set(showsConsumedPercent, forKey: "appearance.showsConsumedPercent") }
    }
    /// Notify at 20 %, 10 % and 0 % remaining, and when a low window resets.
    @Published var usageAlerts: Bool {
        didSet { defaults.set(usageAlerts, forKey: "alerts.usage") }
    }
    /// Providers the user chose not to show: no card, no pill, no alerts,
    /// and their CLI is not asked.
    @Published var hiddenProviders: Set<ProviderID> {
        didSet {
            defaults.set(hiddenProviders.map(\.rawValue).sorted(), forKey: "providers.hidden")
        }
    }
    /// The welcome page runs once. People upgrading from a version without
    /// it already set the app up, so they never see it.
    @Published var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: "onboarding.completed") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        scale = Self.validScale(defaults.object(forKey: "appearance.scale") as? Double ?? 1)
        language = AppLanguage(rawValue: defaults.string(forKey: "appearance.language") ?? "") ?? .system
        position = EdgePosition(rawValue: defaults.string(forKey: "appearance.position") ?? "") ?? .right
        verticalPosition = Self.validVerticalPosition(defaults.object(forKey: "appearance.verticalPosition") as? Double ?? 0.5)
        autoHide = defaults.bool(forKey: "appearance.autoHide")
        // New installs show what is left, matching the ring and the alerts.
        showsConsumedPercent = defaults.object(forKey: "appearance.showsConsumedPercent") as? Bool ?? false
        usageAlerts = defaults.object(forKey: "alerts.usage") as? Bool ?? true
        hiddenProviders = Set((defaults.stringArray(forKey: "providers.hidden") ?? []).compactMap(ProviderID.init(rawValue:)))
        let existingInstall = ["appearance.scale", "appearance.language", "appearance.position",
                               "appearance.autoHide", "appearance.showsConsumedPercent", "alerts.usage"]
            .contains { defaults.object(forKey: $0) != nil }
        hasCompletedOnboarding = defaults.object(forKey: "onboarding.completed") as? Bool ?? existingInstall
    }

    var isSpanish: Bool {
        language == .spanish || (language == .system && Locale.preferredLanguages.first?.hasPrefix("es") == true)
    }
    /// Dates follow the displayed text language while keeping the user's
    /// region and clock preferences, so text and dates never mix languages.
    var locale: Locale {
        let code = isSpanish ? "es" : "en"
        let current = Locale.autoupdatingCurrent
        if current.language.languageCode?.identifier == code { return current }
        var components = Locale.Components(locale: current)
        components.languageComponents = Locale.Language.Components(languageCode: .init(code))
        return Locale(components: components)
    }
    func text(_ english: String, _ spanish: String) -> String { isSpanish ? spanish : english }

    private static func validScale(_ value: Double) -> Double {
        value.isFinite ? min(max(value, scaleRange.lowerBound), scaleRange.upperBound) : 1
    }

    private static func validVerticalPosition(_ value: Double) -> Double {
        value.isFinite ? min(max(value, 0), 1) : 0.5
    }
}
