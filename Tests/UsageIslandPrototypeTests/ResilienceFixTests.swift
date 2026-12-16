import AppKit
import Foundation
import XCTest
@testable import UsageIslandPrototype

private let base = Date(timeIntervalSince1970: 1_700_000_000)

/// Synthetic `get_usage` answers in the CLI's shape.
private func answer(rateLimits: String, available: Bool = true) -> Data {
    Data(#"{"type":"control_response","response":{"subtype":"success","request_id":"usage-island","response":{"rate_limits_available":\#(available),"rate_limits":\#(rateLimits)}}}"#.utf8)
}

private let withLimits = answer(rateLimits: #"{"limits":[{"kind":"session","percent":26,"resets_at":"2023-11-14T23:13:20+00:00"}]}"#)
private let withoutLimits = answer(rateLimits: "null")

final class ClaudeTemporaryFailureTests: XCTestCase {
    func testEmptyAnswerIsTemporaryNotNoPlan() throws {
        XCTAssertThrowsError(try ClaudeUsageResponseParser.limits(from: withoutLimits)) {
            XCTAssertEqual($0 as? ClaudeUsageResponseParser.Failure, .temporarilyUnavailable)
        }
        XCTAssertThrowsError(try ClaudeUsageResponseParser.limits(from: answer(rateLimits: "null", available: false))) {
            XCTAssertEqual($0 as? ClaudeUsageResponseParser.Failure, .limitsUnavailable)
        }
        XCTAssertEqual(ClaudeUsageError.temporarilyUnavailable.issue, .unavailable)
    }

    func testAnEmptyAnswerMakesClaudeCodeFetchFreshLimitsOnce() async throws {
        let clock = MovableClock(base)
        let query = QueuedQuery([withoutLimits, withLimits])
        let provider = ClaudeUsageProvider(clock: clock, makeQuery: { query })
        let snapshot = try await provider.fetchUsage()
        XCTAssertEqual(snapshot.preferredWindow.usedPercent, 26)
        let refreshes = await query.refreshes
        let calls = await query.calls
        XCTAssertEqual(refreshes, 1)
        XCTAssertEqual(calls, 2, "asked again right after the refresh")
    }

    func testFreshLimitsAreFetchedAtMostOncePer20Minutes() async throws {
        let clock = MovableClock(base)
        let query = QueuedQuery([])  // always empty
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600,
                                           limitsRefreshInterval: 1_200, makeQuery: { query })
        _ = try? await provider.fetchUsage()                      // refresh #1
        clock.advance(600)
        _ = try? await provider.fetchUsage()                      // too soon: no refresh
        var refreshes = await query.refreshes
        XCTAssertEqual(refreshes, 1)
        clock.advance(1_200)
        _ = try? await provider.fetchUsage()                      // allowed again
        refreshes = await query.refreshes
        XCTAssertEqual(refreshes, 2)
    }

    func testFailuresBackOffAndASuccessResetsTheInterval() async throws {
        let clock = MovableClock(base)
        // The first attempt also tries a refresh, so it asks twice.
        let query = QueuedQuery([withoutLimits, withoutLimits, withoutLimits, withLimits, withLimits])
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600,
                                           limitsRefreshInterval: 86_400, makeQuery: { query })

        _ = try? await provider.fetchUsage()                      // fails: next wait 10 min
        var wait = await provider.currentWait
        XCTAssertEqual(wait, 600)
        clock.advance(599)
        _ = try? await provider.fetchUsage()
        var calls = await query.calls
        XCTAssertEqual(calls, 2, "still backing off")

        clock.advance(1)
        _ = try? await provider.fetchUsage()                      // fails again: 20 min
        wait = await provider.currentWait
        XCTAssertEqual(wait, 1_200)

        clock.advance(1_200)
        let snapshot = try await provider.fetchUsage()            // succeeds
        XCTAssertEqual(snapshot.preferredWindow.usedPercent, 26)
        wait = await provider.currentWait
        XCTAssertEqual(wait, 300)
        calls = await query.calls
        XCTAssertEqual(calls, 4)
        let refreshes = await query.refreshes
        XCTAssertEqual(refreshes, 1)
    }

    func testBackoffIsCappedAtTheMaximum() async throws {
        let clock = MovableClock(base)
        let query = QueuedQuery(Array(repeating: withoutLimits, count: 24))
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600, makeQuery: { query })
        for _ in 0..<8 {
            _ = try? await provider.fetchUsage()
            clock.advance(await provider.currentWait)
        }
        let wait = await provider.currentWait
        XCTAssertEqual(wait, 3_600)
    }
}

final class ClaudeSignedOutTests: XCTestCase {
    private let noPlanLimits = answer(rateLimits: "null", available: false)
    private let signedOut = #"{"loggedIn":false,"authMethod":"none","apiProvider":"firstParty"}"#

    func testSignedOutAsksToSignInAndChecksAgainWithoutBackoff() async throws {
        let clock = MovableClock(base)
        let query = SignInQuery(usage: [noPlanLimits, noPlanLimits, withLimits], status: signedOut)
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600, makeQuery: { query })
        do {
            _ = try await provider.fetchUsage()
            XCTFail("expected a sign-in error")
        } catch {
            XCTAssertEqual(error as? ClaudeUsageError, .signedOut)
            XCTAssertEqual((error as? ClaudeUsageError)?.issue, .notSignedIn)
        }
        var wait = await provider.currentWait
        XCTAssertEqual(wait, 300, "no backoff while signed out")
        clock.advance(300)
        _ = try? await provider.fetchUsage()
        wait = await provider.currentWait
        XCTAssertEqual(wait, 300)

        // Signed in again: the next regular check shows the limits.
        await query.signIn()
        clock.advance(300)
        let snapshot = try await provider.fetchUsage()
        XCTAssertEqual(snapshot.preferredWindow.usedPercent, 26)
    }

    func testSigningOutAfterAReadingAsksToSignInInsteadOfLookingStale() async throws {
        let clock = MovableClock(base)
        let query = SignInQuery(usage: [withLimits, noPlanLimits, withLimits], status: signedOut)
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600, makeQuery: { query })
        let first = try await provider.fetchUsage()
        XCTAssertEqual(first.preferredWindow.usedPercent, 26)

        clock.advance(300)
        do {
            _ = try await provider.fetchUsage()
            XCTFail("expected a sign-in error, not the old reading")
        } catch {
            XCTAssertEqual(error as? ClaudeUsageError, .signedOut)
        }

        await query.signIn()
        clock.advance(300)
        let again = try await provider.fetchUsage()
        XCTAssertEqual(again.preferredWindow.usedPercent, 26)
    }

    func testSignedOutWithNoUsableAnswerIsCheckedAgainWithoutBackoff() async throws {
        let clock = MovableClock(base)
        let query = SignInQuery(usage: [Data(), Data(), withLimits], status: signedOut)
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600, makeQuery: { query })
        for _ in 0..<2 {
            do {
                _ = try await provider.fetchUsage()
                XCTFail("expected a sign-in error")
            } catch {
                XCTAssertEqual(error as? ClaudeUsageError, .signedOut)
            }
            let wait = await provider.currentWait
            XCTAssertEqual(wait, 300, "no backoff while signed out")
            clock.advance(300)
        }
        await query.signIn()
        let snapshot = try await provider.fetchUsage()
        XCTAssertEqual(snapshot.preferredWindow.usedPercent, 26)
    }

    func testSigningInAgainShowsTheLimitsWithinAMinute() async throws {
        let clock = MovableClock(base)
        let query = SignInQuery(usage: [noPlanLimits, withLimits], status: signedOut)
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600,
                                           signedOutCheckInterval: 60, makeQuery: { query })
        do {
            _ = try await provider.fetchUsage()
            XCTFail("expected a sign-in error")
        } catch {
            XCTAssertEqual(error as? ClaudeUsageError, .signedOut)
        }
        var checks = await query.statusCalls
        XCTAssertEqual(checks, 1)

        // Still signed out a minute later: one local check, no reading.
        clock.advance(60)
        _ = try? await provider.fetchUsage()
        checks = await query.statusCalls
        XCTAssertEqual(checks, 2)
        var readings = await query.usageCalls
        XCTAssertEqual(readings, 1)

        // Within the minute: not even the local check.
        clock.advance(30)
        _ = try? await provider.fetchUsage()
        checks = await query.statusCalls
        XCTAssertEqual(checks, 2)

        // Signed in: the next check, well before five minutes, reads the limits.
        await query.signIn()
        clock.advance(30)
        let snapshot = try await provider.fetchUsage()
        XCTAssertEqual(snapshot.preferredWindow.usedPercent, 26)
        readings = await query.usageCalls
        XCTAssertEqual(readings, 2)
    }

    func testAnAPIKeyAccountStillHasNoPlanLimits() async throws {
        let clock = MovableClock(base)
        let query = SignInQuery(usage: [noPlanLimits], status: #"{"loggedIn":true,"authMethod":"apiKey"}"#)
        let provider = ClaudeUsageProvider(clock: clock, queryInterval: 300, maximumBackoff: 3_600, makeQuery: { query })
        do {
            _ = try await provider.fetchUsage()
            XCTFail("expected no plan limits")
        } catch {
            XCTAssertEqual(error as? ClaudeUsageError, .noPlanLimits)
        }
        let wait = await provider.currentWait
        XCTAssertEqual(wait, 600, "an account without plan limits still backs off")
    }

    func testOnlyAnExplicitSignedOutAnswerCounts() {
        XCTAssertTrue(ClaudeAuthStatusParser.isSignedOut(Data(signedOut.utf8)))
        XCTAssertFalse(ClaudeAuthStatusParser.isSignedOut(Data(#"{"loggedIn":true,"authMethod":"claude.ai"}"#.utf8)))
        XCTAssertFalse(ClaudeAuthStatusParser.isSignedOut(Data()), "an older CLI without auth status")
        XCTAssertFalse(ClaudeAuthStatusParser.isSignedOut(Data("error: unknown command 'auth'".utf8)))
    }
}

final class CodexExpiredSignInTests: XCTestCase {
    func testRejectedSignInMeansNotSignedIn() async throws {
        let provider = CodexUsageProvider(client: RejectingCodexClient(), clock: MovableClock(base))
        do {
            _ = try await provider.fetchUsage()
            XCTFail("expected a sign-in error")
        } catch {
            XCTAssertEqual(error as? CodexUsageError, .notAuthenticated)
            XCTAssertEqual((error as? CodexUsageError)?.issue, .notSignedIn)
        }
        try? await provider.shutdown()
    }
}

@MainActor
final class SelfHealingPauseTests: XCTestCase {
    func testPollsSkipWhileLockedAndResumeWithoutAnyNotification() async throws {
        let counter = Counter()
        let model = try AppModel(providerAdapters: [CountingCodex(counter: counter)], clock: MovableClock(base), initialSnapshots: [])
        let locked = Flag()
        let controller = UsageRefreshController(
            model: model, notifications: NotificationCenter(), distributedNotifications: NotificationCenter(),
            powerNotifications: NotificationCenter(), interval: .milliseconds(20), isLowPowerMode: { false },
            isScreenLocked: { locked.value }, areDisplaysAsleep: { false }
        )
        controller.start()
        defer { controller.stop() }
        try await eventually { await counter.value >= 2 }

        locked.value = true
        XCTAssertTrue(controller.isPaused)
        try await Task.sleep(for: .milliseconds(60))
        let whileLocked = await counter.value
        try await Task.sleep(for: .milliseconds(120))
        let stillLocked = await counter.value
        XCTAssertLessThanOrEqual(stillLocked - whileLocked, 1)

        // The unlock notification is never posted: polling heals by itself.
        locked.value = false
        try await eventually { await counter.value > stillLocked + 1 }
    }

    func testUnlockNotificationRefreshesAtOnce() async throws {
        let counter = Counter()
        let model = try AppModel(providerAdapters: [CountingCodex(counter: counter)], clock: MovableClock(base), initialSnapshots: [])
        let distributed = NotificationCenter()
        let controller = UsageRefreshController(
            model: model, notifications: NotificationCenter(), distributedNotifications: distributed,
            powerNotifications: NotificationCenter(), interval: .seconds(3_600), isLowPowerMode: { false },
            isScreenLocked: { false }, areDisplaysAsleep: { false }
        )
        controller.start()
        defer { controller.stop() }
        distributed.post(name: UsageRefreshController.screenUnlocked, object: nil)
        try await eventually { await counter.value >= 1 }
    }

    private func eventually(_ condition: @escaping @MainActor () async -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !(await condition()) {
            guard ContinuousClock.now < deadline else { return XCTFail("condition not reached") }
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}

private final class MovableClock: UsageClock, @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date
    init(_ start: Date) { current = start }
    func now() -> Date { lock.withLock { current } }
    func advance(_ seconds: TimeInterval) { lock.withLock { current += seconds } }
}

private actor QueuedQuery: ClaudeUsageQuerying {
    private var answers: [Data]
    private(set) var calls = 0
    private(set) var refreshes = 0
    init(_ answers: [Data]) { self.answers = answers }
    func queryUsage() async throws -> Data {
        calls += 1
        return answers.isEmpty ? withoutLimits : answers.removeFirst()
    }
    func refreshLimits() async throws { refreshes += 1 }
}

private actor SignInQuery: ClaudeUsageQuerying {
    private var usage: [Data]
    private var status: Data
    init(usage: [Data], status: String) {
        self.usage = usage
        self.status = Data(status.utf8)
    }
    private(set) var statusCalls = 0
    private(set) var usageCalls = 0
    func signIn() { status = Data(#"{"loggedIn":true,"authMethod":"claude.ai"}"#.utf8) }
    func queryUsage() async throws -> Data {
        usageCalls += 1
        return usage.isEmpty ? withLimits : usage.removeFirst()
    }
    func authStatus() async throws -> Data {
        statusCalls += 1
        return status
    }
}

private actor RejectingCodexClient: CodexUsageClient {
    func start() async throws {}
    func request(method: String, params: JSONValue?) async throws -> JSONValue {
        if method == "account/read" {
            return .object(["requiresOpenaiAuth": .bool(true),
                            "account": .object(["type": .string("chatgpt"), "email": .null, "planType": .string("pro")])])
        }
        throw JSONRPCError.remoteAuthenticationRejected
    }
    func notifications() async throws -> AsyncThrowingStream<JSONRPCNotification, Error> {
        AsyncThrowingStream { $0.finish() }
    }
    func shutdown() async throws {}
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var stored = false
    var value: Bool {
        get { lock.withLock { stored } }
        set { lock.withLock { stored = newValue } }
    }
}

private actor Counter {
    private(set) var value = 0
    func increment() { value += 1 }
}

private struct CountingCodex: UsageProvider {
    let id: ProviderID = .codex
    let counter: Counter
    func fetchUsage() async throws -> UsageSnapshot {
        await counter.increment()
        return try UsageSnapshot(
            provider: .codex,
            preferredWindow: UsageWindow(durationMinutes: 10_080, usedPercent: 5, resetsAt: nil),
            additionalWindows: [], weeklySpend: nil, freshness: .fresh, isActivelyUsed: false, capturedAt: base
        )
    }
}
