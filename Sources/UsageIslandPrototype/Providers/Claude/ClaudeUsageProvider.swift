import Foundation

enum ClaudeUsageError: Error, Equatable, Sendable {
    /// No reading yet.
    case notConnected
    case invalidRecord
    /// No `claude` executable was found.
    case cliNotFound
    /// The CLI answered that this account has no plan limits.
    case noPlanLimits
    /// Claude Code says nobody is signed in.
    case signedOut
    /// The CLI ran but gave no usable answer (often: not signed in).
    case queryFailed
    /// Plan limits apply but none were available this time.
    case temporarilyUnavailable
}

extension ClaudeUsageError: ProviderIssueReporting {
    var issue: ProviderIssue {
        switch self {
        case .cliNotFound: .notInstalled
        case .noPlanLimits: .noPlanLimits
        case .queryFailed, .signedOut: .notSignedIn
        case .notConnected, .invalidRecord, .temporarilyUnavailable: .unavailable
        }
    }
}

/// Claude plan limits from the installed Claude Code CLI's structured
/// `/usage` answer, which covers every surface (terminal, desktop app,
/// claude.ai). Claude's usage service throttles frequent reads, so the CLI is
/// asked at most once per `queryInterval`, and after failed answers the wait
/// doubles (up to `maximumBackoff`) until one succeeds. Nothing is estimated
/// and no credentials are read.
actor ClaudeUsageProvider: UsageProvider {
    nonisolated let id: ProviderID = .claude
    private static let shortWindowDuration = 300

    private let clock: any UsageClock
    /// A reading older than this may miss recent usage, so it is stale.
    private let freshnessInterval: TimeInterval
    private let queryInterval: TimeInterval
    private let maximumBackoff: TimeInterval
    private var consecutiveFailures = 0
    /// How often an empty answer may make Claude Code fetch fresh limits,
    /// which reaches Claude's usage service.
    private let limitsRefreshInterval: TimeInterval
    private var lastLimitsRefresh: Date?
    /// How often the sign-in end date is read again once Claude Code has
    /// reported one, and how often it is looked for while it has not (older
    /// versions never report it).
    private let signInCheckInterval: TimeInterval
    private let signInRecheckInterval: TimeInterval
    private var lastSignInCheck: Date?
    private var signInExpiresAt: Date?
    /// While signed out, how often Claude Code is asked whether someone
    /// signed in again (a local check), so the limits come back within a
    /// minute instead of at the next five-minute reading.
    private let signedOutCheckInterval: TimeInterval
    private var lastSignedOutCheck: Date?
    private let makeQuery: @Sendable () -> (any ClaudeUsageQuerying)?
    private var lastQueryAttempt: Date?
    private var queried: (limits: ClaudeUsageResponseParser.Limits, capturedAt: Date)?
    private var inFlightQuery: Task<Void, Never>?
    /// Why the last CLI query produced nothing, reported when no reading exists.
    private var lastQueryError: ClaudeUsageError?

    init(
        clock: any UsageClock,
        freshnessInterval: TimeInterval = 15 * 60,
        queryInterval: TimeInterval = 300,
        maximumBackoff: TimeInterval = 3_600,
        limitsRefreshInterval: TimeInterval = 20 * 60,
        signInCheckInterval: TimeInterval = 3_600,
        signInRecheckInterval: TimeInterval = 86_400,
        signedOutCheckInterval: TimeInterval = 60,
        makeQuery: @escaping @Sendable () -> (any ClaudeUsageQuerying)? = { nil }
    ) {
        self.clock = clock
        self.freshnessInterval = freshnessInterval
        self.queryInterval = queryInterval
        self.maximumBackoff = max(queryInterval, maximumBackoff)
        self.limitsRefreshInterval = limitsRefreshInterval
        self.signInCheckInterval = signInCheckInterval
        self.signInRecheckInterval = signInRecheckInterval
        self.signedOutCheckInterval = signedOutCheckInterval
        self.makeQuery = makeQuery
    }

    /// Locates `claude` on each query, so installing or moving it later works.
    static func cliQuery(locator: ExecutableLocator) -> @Sendable () -> (any ClaudeUsageQuerying)? {
        { (try? locator.locate("claude")).map { ClaudeUsageCommand(executableURL: $0) } }
    }

    func fetchUsage() async throws -> UsageSnapshot {
        await refreshQueryIfDue()
        // Signed out after an earlier reading: say so. The store keeps that
        // reading, marked stale, and shows the sign-in hint under it.
        if lastQueryError == .signedOut { throw ClaudeUsageError.signedOut }
        guard let queried else { throw lastQueryError ?? ClaudeUsageError.notConnected }
        var snapshot = try Self.snapshot(
            windows: queried.limits.windows,
            capturedAt: queried.capturedAt,
            lastActivityAt: nil,
            now: clock.now(),
            freshnessInterval: freshnessInterval
        )
        snapshot.signInExpiresAt = signInExpiresAt
        return snapshot
    }

    private func refreshQueryIfDue() async {
        if let inFlightQuery { return await inFlightQuery.value }
        let now = clock.now()
        if let lastQueryAttempt, now.timeIntervalSince(lastQueryAttempt) < currentWait {
            guard await signedInAgain(now: now) else { return }
            // Another caller may have started a reading meanwhile.
            if let inFlightQuery { return await inFlightQuery.value }
        }
        lastQueryAttempt = now
        guard let query = makeQuery() else {
            lastQueryError = .cliNotFound
            return
        }
        let task = Task {
            do {
                let limits: ClaudeUsageResponseParser.Limits
                do {
                    limits = try ClaudeUsageResponseParser.limits(from: await query.queryUsage())
                } catch ClaudeUsageResponseParser.Failure.temporarilyUnavailable where self.mayRefreshLimits() {
                    // Claude Code's copy of the limits expired while it was
                    // idle: have it fetch them, then ask again.
                    self.noteLimitsRefresh()
                    try? await query.refreshLimits()
                    limits = try ClaudeUsageResponseParser.limits(from: await query.queryUsage())
                }
                self.store(limits)
                if self.signInCheckIsDue() {
                    self.noteSignInExpiry((try? await query.authStatus()).flatMap(ClaudeAuthStatusParser.signInExpiry))
                }
            } catch ClaudeUsageResponseParser.Failure.limitsUnavailable {
                // A signed-out Claude Code also answers "no plan limits".
                if let status = try? await query.authStatus(), ClaudeAuthStatusParser.isSignedOut(status) {
                    self.noteSignedOut()
                } else {
                    self.noteQueryFailure(.noPlanLimits)
                }
            } catch let failure as ClaudeUsageResponseParser.Failure {
                switch failure {
                case .limitsUnavailable: self.noteQueryFailure(.noPlanLimits)
                case .temporarilyUnavailable: self.noteQueryFailure(.temporarilyUnavailable)
                case .noResponse, .requestFailed: await self.noteFailedQuery(query)
                }
            } catch {
                await self.noteFailedQuery(query)
            }
        }
        inFlightQuery = task
        await task.value
        inFlightQuery = nil
    }

    /// Claude is asked at most once per wait, so a refresh before then keeps
    /// the last reading. Signed out it is checked every minute instead.
    func nextReadingDate() -> Date? {
        guard inFlightQuery == nil, lastQueryError != .signedOut, let lastQueryAttempt else { return nil }
        let next = lastQueryAttempt.addingTimeInterval(currentWait)
        return next > clock.now() ? next : nil
    }

    /// The wait before the next query: the normal interval, doubled for
    /// each failed answer in a row, capped at `maximumBackoff`.
    var currentWait: TimeInterval {
        min(queryInterval * pow(2, Double(min(consecutiveFailures, 10))), maximumBackoff)
    }

    /// Asked only after a good reading, so a signed-in Claude Code is the
    /// one answering.
    private func signInCheckIsDue() -> Bool {
        guard let lastSignInCheck else { return true }
        let interval = signInExpiresAt == nil ? signInRecheckInterval : signInCheckInterval
        return clock.now().timeIntervalSince(lastSignInCheck) >= interval
    }

    private func noteSignInExpiry(_ date: Date?) {
        lastSignInCheck = clock.now()
        signInExpiresAt = date
    }

    private func mayRefreshLimits() -> Bool {
        guard let lastLimitsRefresh else { return true }
        return clock.now().timeIntervalSince(lastLimitsRefresh) >= limitsRefreshInterval
    }

    private func noteLimitsRefresh() {
        lastLimitsRefresh = clock.now()
    }

    private func store(_ limits: ClaudeUsageResponseParser.Limits) {
        queried = (limits, clock.now())
        lastQueryError = nil
        consecutiveFailures = 0
    }

    private func noteQueryFailure(_ error: ClaudeUsageError) {
        lastQueryError = error
        consecutiveFailures += 1
    }

    /// While signed out, at most every `signedOutCheckInterval`: whether
    /// Claude Code now says someone is signed in.
    private func signedInAgain(now: Date) async -> Bool {
        guard lastQueryError == .signedOut else { return false }
        if let lastSignedOutCheck, now.timeIntervalSince(lastSignedOutCheck) < signedOutCheckInterval { return false }
        lastSignedOutCheck = now
        guard let status = try? await makeQuery()?.authStatus() else { return false }
        return ClaudeAuthStatusParser.isSignedIn(status)
    }

    /// A signed-out Claude Code may also give no usable answer at all. Told
    /// apart so that it is checked again without backoff.
    private func noteFailedQuery(_ query: any ClaudeUsageQuerying) async {
        if let status = try? await query.authStatus(), ClaudeAuthStatusParser.isSignedOut(status) {
            noteSignedOut()
        } else {
            noteQueryFailure(.queryFailed)
        }
    }

    /// No backoff: checking every interval shows the limits within minutes
    /// of signing in again.
    private func noteSignedOut() {
        lastQueryError = .signedOut
        consecutiveFailures = 0
    }

    static func snapshot(
        windows limits: [ClaudeUsageResponseParser.Limits.Window],
        capturedAt: Date,
        lastActivityAt: Date?,
        now: Date,
        freshnessInterval: TimeInterval
    ) throws -> UsageSnapshot {
        let windows = try limits.map { limit in
            guard let used = UsagePercent.canonical(limit.usedPercentage) else { throw ClaudeUsageError.invalidRecord }
            return try UsageWindow(durationMinutes: limit.durationMinutes, usedPercent: used,
                                   resetsAt: limit.resetsAt, scope: limit.scope)
        }
        // The pill shows the session when there is one, else the weekly limit.
        let preferredIndex = windows.firstIndex { $0.durationMinutes == shortWindowDuration && $0.scope == nil }
            ?? windows.firstIndex { $0.scope == nil }
            ?? windows.startIndex
        guard windows.indices.contains(preferredIndex) else { throw ClaudeUsageError.invalidRecord }
        var others = windows
        let preferred = others.remove(at: preferredIndex)

        var snapshot = try UsageSnapshot(
            provider: .claude,
            preferredWindow: preferred,
            additionalWindows: others,
            weeklySpend: nil,
            freshness: now.timeIntervalSince(capturedAt) <= freshnessInterval ? .fresh : .stale,
            isActivelyUsed: false,
            capturedAt: capturedAt
        )
        snapshot.lastActivityAt = lastActivityAt
        return snapshot
    }
}
