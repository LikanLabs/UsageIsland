import Foundation
import XCTest
@testable import UsageIslandPrototype

@MainActor
final class HiddenProvidersTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testAHiddenProviderIsNeitherReadNorShown() async throws {
        let codex = CountingProvider(id: .codex, snapshot: try snapshot(.codex, used: 20))
        let claude = CountingProvider(id: .claude, snapshot: try snapshot(.claude, used: 90))
        let model = try AppModel(providerAdapters: [codex, claude], clock: HiddenClock(now), initialSnapshots: [])
        await model.refreshUsage()
        XCTAssertEqual(model.visibleProviderIDs, [.codex, .claude])
        XCTAssertEqual(model.displayedProviderID, .claude, "the most critical one")

        model.setHiddenProviders([.claude])
        XCTAssertEqual(model.visibleProviderIDs, [.codex])
        XCTAssertNil(model.snapshot(for: .claude), "its reading is dropped, so alerts ignore it")
        XCTAssertEqual(model.displayedProviderID, .codex, "the pill moves to the shown one")
        XCTAssertEqual(model.installedProviderIDs, [.codex, .claude], "still offered in the settings")

        await model.refreshUsage()
        await model.refreshUsage(for: .claude)
        let claudeReads = await claude.reads
        XCTAssertEqual(claudeReads, 1, "its CLI is not asked while hidden")
        let codexReads = await codex.reads
        XCTAssertEqual(codexReads, 2)
        XCTAssertNil(model.snapshot(for: .claude))
    }

    func testShowingAProviderAgainReadsItRightAway() async throws {
        let codex = CountingProvider(id: .codex, snapshot: try snapshot(.codex, used: 20))
        let claude = CountingProvider(id: .claude, snapshot: try snapshot(.claude, used: 40))
        let model = try AppModel(providerAdapters: [codex, claude], clock: HiddenClock(now), initialSnapshots: [])
        model.setHiddenProviders([.claude])
        await model.refreshUsage()
        XCTAssertNil(model.snapshot(for: .claude))

        model.setHiddenProviders([])
        for _ in 0..<100 where model.snapshot(for: .claude) == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(model.snapshot(for: .claude)?.preferredWindow.usedPercent, 40)
        XCTAssertEqual(model.visibleProviderIDs, [.codex, .claude])
    }

    func testTheChoiceIsSaved() {
        let defaults = TestDefaults.make()
        let preferences = AppPreferences(defaults: defaults)
        XCTAssertEqual(preferences.hiddenProviders, [], "new installs show everything")
        preferences.hiddenProviders = [.codex]
        XCTAssertEqual(AppPreferences(defaults: defaults).hiddenProviders, [.codex])
        defaults.set(["codex", "someday"], forKey: "providers.hidden")
        XCTAssertEqual(AppPreferences(defaults: defaults).hiddenProviders, [.codex], "unknown names are ignored")
    }

    func testAProviderShownAgainStartsItsAlertsOver() throws {
        var policy = UsageAlertPolicy()
        XCTAssertTrue(policy.alerts(for: [try snapshot(.claude, used: 50)]).isEmpty, "first reading")
        // Hidden: no reading at all.
        XCTAssertTrue(policy.alerts(for: [try snapshot(.codex, used: 10)]).isEmpty)
        // Shown again much lower: a first reading again, not a drop it saw.
        XCTAssertTrue(policy.alerts(for: [try snapshot(.claude, used: 95)]).isEmpty)
        // Then a change it did see alerts as usual.
        XCTAssertFalse(policy.alerts(for: [try snapshot(.claude, used: 100)]).isEmpty)
    }

    private func snapshot(_ id: ProviderID, used: Int) throws -> UsageSnapshot {
        try UsageSnapshot(
            provider: id,
            preferredWindow: UsageWindow(durationMinutes: 300, usedPercent: used, resetsAt: now.addingTimeInterval(3_600)),
            additionalWindows: [],
            weeklySpend: nil,
            freshness: .fresh,
            isActivelyUsed: false,
            capturedAt: now
        )
    }
}

private actor CountingProvider: UsageProvider {
    nonisolated let id: ProviderID
    private let snapshot: UsageSnapshot
    private(set) var reads = 0

    init(id: ProviderID, snapshot: UsageSnapshot) {
        self.id = id
        self.snapshot = snapshot
    }

    func fetchUsage() async throws -> UsageSnapshot {
        reads += 1
        return snapshot
    }
}

private struct HiddenClock: UsageClock {
    let value: Date
    init(_ value: Date) { self.value = value }
    func now() -> Date { value }
}
