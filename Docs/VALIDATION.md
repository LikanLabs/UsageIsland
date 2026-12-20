# Validation — 2026-12-20 (release 0.1.25)

- The release run passed on its first attempt. Release and tap checksums
  match (52dfc7b8…); the log shows "The staple and validate action worked!";
  `brew upgrade --cask usage-island` installed 0.1.25, `spctl` reports
  `source=Notarized Developer ID`, and it runs.

# Validation — 2026-12-20 (refresh with only Claude shown)

- With Codex hidden, the refresh button seemed to do nothing: Claude is read
  at most every five minutes, so a refresh before then kept the same reading
  and "Updated 2 minutes ago". A refresh the user asks for that brings
  nothing newer now shows "Next reading in N min" (from the last query and
  the current wait, rounded up), cleared by the next newer reading; when the
  countdown ends, the app reads again at once while the panel is open
  (closed, the automatic refresh and its pauses handle it). Claude is never
  asked more often than before.
- Not clicked in the running app (this session cannot click it); the
  countdown, the read at zero with the panel open and none with it closed
  are covered by tests.
- `swift test`: 329 tests pass; `./Scripts/verify-resilience.sh` passes.

# Validation — 2026-12-16 (release 0.1.24)

- v0.1.23 (hiding a provider) was cancelled after 15 minutes queued with no
  macos-26 runner and was not retried: 0.1.24 carries it plus the short side
  panel fix, so v0.1.23 stays an unpublished tag.
- v0.1.24: the first run was cancelled the same way; the rerun got a runner
  but `ManagedProcessTests.testDirectExitAbortsWriteWhenDescendantRetainsStdin`
  hit its outer timeout on the slow runner (unchanged test; locally 0.15 s,
  three of three); the next rerun passed verify, then release was cancelled
  waiting for a runner; the third rerun published it.
- Release and tap checksums match (3b99cb3c…); the log shows "The staple and
  validate action worked!"; `brew upgrade --cask usage-island` installed
  0.1.24, `spctl` reports `source=Notarized Developer ID`, and it runs.

# Validation — 2026-12-16 (short side panel beside the pill)

- With one provider shown the panel is much shorter than its window, which
  is as tall as the settings page. Near the top or bottom of an edge the
  window is pushed back on screen, and the short panel moved with it, away
  from the pill ("hay que centrar nuevamente"). A side panel now centers on
  the pill and only moves as far as it must to stay on screen and inside its
  window, for whatever page it shows; the hover area follows it. The notch
  is unchanged.
- Live check on the user's Mac with Claude only and the pill moved near the
  bottom for a moment: the panel sat level with the pill and stopped at the
  Dock; the pill's saved spot was then restored. Not tried by dragging.
- `swift test`: 326 tests pass; `./Scripts/verify-resilience.sh` passes.

# Validation — 2026-12-16 (hide a provider)

- At the user's request ("Agrega ocultar proveedor"), the settings page has
  one "Show Codex" / "Show Claude" switch per installed provider (and any
  hidden one), in the first group. A hidden provider's reading is dropped, so its card, the
  pill and its alerts ignore it, and its CLI is no longer asked; showing it
  again reads it right away and its alerts start over, like a first reading.
  The last shown provider cannot be hidden. Saved as `providers.hidden`.
- The settings page keeps its height. A first version with one row of toggle
  buttons (391 points of content for 418 available) was hard to read, said
  the user; they chose two switches like the other settings. With dividers
  around each they measured 426 points, so the two sit together without one
  between them: 417 points, rendered offscreen with Codex hidden.
- Not tried by clicking in the running app (this session cannot click it).
- `swift test`: 322 tests pass; `./Scripts/verify-resilience.sh` passes.

# Validation — 2026-12-16 (release 0.1.22)

- Every release step passed on the first run. The tap's cask matches the
  ZIP, `spctl` reports "source=Notarized Developer ID", and `brew upgrade`
  installed 0.1.22. The diagnostic build for pill taps over full-screen
  apps (which includes this change) kept running in its place.

# Validation — 2026-12-16 (limits back within a minute after signing in)

- With 0.1.21 the user signed in again and the Claude card came back by
  itself, without restarting the app (seen live), but only at the next
  five-minute reading; the user found the wait confusing.
- While signed out, the app now asks `claude auth status --json` (local,
  sign-in state only) at most every minute and reads the limits as soon as
  it reports someone signed in. `get_usage` is still not read more often.
  Covered by a synthetic test; signing in again was not repeated live.
- `swift test`: 318 tests pass; `./Scripts/verify-resilience.sh` passes.

# Validation — 2026-12-16 (release 0.1.21)

- The first release run waited about 10 minutes for a `macos-26` runner for
  `verify`; the `release` job then got none and was cancelled after 15
  minutes, before any step ran. `gh run rerun --failed` passed every step.
- The tap's cask matches the ZIP, `spctl` reports "source=Notarized Developer
  ID", and `brew upgrade` installed 0.1.21. The app was not relaunched into
  it: a temporary diagnostic build (pill taps over a full-screen app) was
  running in its place.
- The daily "CLI watch" passed on all of its last 30 runs; the newest checked
  Codex 0.178.0 and Claude Code 2.1.348.

# Validation — 2026-11-27 (signed out after a reading, cut-off stale line)

- The user reported a line on the Claude card that could not be read whole:
  "Último consumo conocido · pendiente de ac…". Claude Code's sign-in had
  ended (`claude auth status --json`: `loggedIn` false; `get_usage` answered
  `rate_limits_available` false), but the provider kept returning its earlier
  reading, so the card looked stale instead of asking to sign in.
- The provider now reports "signed out" even when it holds an earlier
  reading; the store keeps that reading, stale, with the sign-in hint. The
  Spanish stale line is shorter ("… · sin actualizar") and shrinks to fit.
- Real data: a temporary build, started while signed out, showed "Inicia
  sesión en Claude Code: ejecuta claude auth login". Signing out after a
  reading is covered by a synthetic test only.
- After the user signed in again (`loggedIn` true, `get_usage` with three
  limit rows, also from a clean environment), the running 0.1.20 kept asking
  to sign in for over five minutes; restarting it showed the limits at once.
  The cause was not reproduced (that would need signing the user out). The
  likely one: a signed-out Claude Code gave the app no usable answer, which
  counted as an ordinary failure and backed off up to an hour. A failed
  answer now also asks `claude auth status --json`; when it says signed out,
  the app checks again every five minutes, as it already did for "no plan
  limits".
- `swift test`: 317 tests pass; `./Scripts/verify-resilience.sh` passes.

# Validation — 2026-11-15 (release 0.1.20)

- The first two release runs stopped at notarization: Apple answered 403, "A
  required agreement is missing or has expired". After the user accepted the
  agreement in the developer account, a re-run a few minutes later passed
  every step; nothing had been published in between.
- The tap's cask matches the ZIP, `spctl` reports "source=Notarized Developer
  ID", and the app relaunched itself into 0.1.20 after `brew upgrade`.
- The "CLI watch" workflow ran once by hand on GitHub and passed against
  Codex 0.169.0 and Claude Code 2.1.325, the newest of that day.

# Validation — 2026-11-15 (card notes, CLI watch, test settings)

- At the user's request ("avanza con la 0.1.20"), provider cards gained
  one-line notes for what the CLIs report besides the windows: Codex's saved
  resets with the next expiry, a Codex workspace stop, and the end of the
  Claude Code sign-in during its last three days. Each note adds one 24-point
  line to its card, like the forecast.
- Real data, installed CLIs (Codex 0.153.4, Claude Code 2.1.325): Codex
  answered `rateLimitResetCredits` with `availableCount` 3 and three
  `available` credits; a temporary build showed "3 reinicios guardados · el
  próximo vence el 30 nov" on the Codex card. `claude auth status --json`
  answered `loginExpiresAt` eight days ahead, so the sign-in note was not on
  screen; it and the workspace stop are covered by synthetic tests only.
  Claude Code 2.1.325 answered `get_usage` in the shape the app parses.
- `Scripts/check-cli-compatibility.sh` passes against the installed CLIs and
  fails with 20 findings against a stand-in executable that offers nothing.
  It was not run locally against freshly downloaded CLIs (this session may
  not execute them); the daily "CLI watch" workflow does that on GitHub.
- Tests kept their settings in real `UserDefaults` suites; although each was
  removed, macOS wrote a preferences file for it afterwards (555 had piled up
  on this Mac). They now use an in-memory store; a full run leaves none.
- `swift test`: 315 tests pass; `./Scripts/verify-resilience.sh` passes.

# Validation — 2026-10-27 (release 0.1.19)

- Every release step passed: the tap's cask matches the ZIP, the notarization
  log reports "source=Notarized Developer ID", and the app relaunched itself
  into 0.1.19 after `brew upgrade`, with the pill at its saved spot.

# Validation — 2026-10-27 (side pill dragged along its edge)

- At the user's request, a pill on the left or right edge moves up or down
  when dragged. A press that moves more than 4 points drags it; a plain click
  still opens the panel. The spot is saved as `appearance.verticalPosition`
  (0 bottom, 1 top, default 0.5) for both sides; the notch pill ignores it.
  The panel opens beside the pill and stops at the top or bottom of the
  usable area. Auto-hide keeps the pill shown during a drag and reveals it
  where it is. It follows the pointer exactly; dropped within 24 points of
  the middle, it snaps back to the center.
- The user tried it by hand in a temporary build (synthetic mouse events
  need an Accessibility permission this session does not have): drags to the
  bottom, the top and in between were saved, clicks opened the panel beside
  the pill, clamped at both ends, and the last drags ended without opening
  it. Afterwards the center snap was widened from 6 to 24 points (a drop
  about 40 points from the middle had not snapped) and moved to the drop, so
  the pill no longer sticks while passing the middle.
- `swift test`: 303 tests pass; `./Scripts/verify-resilience.sh` passes,
  including 30 new dragged side-pill cases.

# Validation — 2026-10-27 (release 0.1.18)

- Every release step passed. The ZIP's SHA-256 matches the tap's cask, the
  ticket is stapled, `spctl` reports "accepted, source=Notarized Developer
  ID", and the app relaunched itself into 0.1.18 after `brew upgrade`,
  showing "69%" over "1h 33m".

# Validation — 2026-10-27 (pill counts down to a full limit)

- At the user's request, the caption under the pill's percentage shows the
  time until its limit is back to 100 % ("1h 53m", "3d 4h") instead of the
  limit's name. The name ("5 hours", "weekly") stays while none of the limit
  is used or no future reset time is known. A used-up limit still shows the
  countdown in large type over "until reset". VoiceOver reads the name and
  the countdown.
- Previewed in the real app from a temporary build, then unregistered and
  deleted: "80%" over "1h 53m" at the right edge (75 % size), and "80%
  1h 52m" at the notch, both inside the pill.
- `swift test`: 303 tests pass; `./Scripts/verify-resilience.sh` passes.

# Validation — 2026-10-27 (release 0.1.17)

- Every release step passed. The ZIP's SHA-256 matches the tap's cask, the
  notarization ticket is stapled, and `spctl` reports the installed app
  "accepted, source=Notarized Developer ID", signed by IGNITE SPA.
- `brew upgrade --cask usage-island` installed it, and the running app
  relaunched itself into 0.1.17.

# Validation — 2026-10-26 (quick wins from the usage research)

- The pill shows the weekly limit instead of the 5-hour session once the
  week has 10 % or less left and less than the session, so a used-up week no
  longer hides behind a full session. Lower weekly percentages alone do not
  take over: the two percentages measure budgets of different sizes.
- A reset observed in fresh readings at least ten minutes before its
  scheduled time, giving back at least 15 points, alerts as "Reset ahead of
  schedule", whatever the level.
- When a limit that stops all work runs out, the alert adds how much the
  other tool has left, from its fresh reading only.
- Reset labels under a day away show the time left and the clock time
  ("1h 48m · 16:40"; "14h · 23:59" from ten hours), measured to fit a row of
  three gauges; the long label adds ", a las 16:40" (or "mañana a la 1:05").
- The README lists concrete consequences of reading only from the CLIs.
- `swift test`: 302 tests pass.

# Validation — 2026-10-26 (first signed and notarized release, 0.1.16)

- v0.1.15 never shipped. Its first run stopped waiting after 30 minutes
  while Apple processed the new team's first submission, which Apple
  accepted about 1 h 30 min after upload; its second run lost the runner's
  connection while waiting. The tag remains, without a release.
- `notarize-app.sh` now submits, then waits in 15-minute rounds for up to
  five hours, retrying after errors, and prints Apple's log on rejection. The
  manual "Notarization status" workflow lists recent submissions.
- 0.1.16: every release step passed. The downloaded ZIP matches its SHA-256
  and the tap's cask. The app is signed "Developer ID Application: IGNITE
  SPA (D3RW6RQF98)" with the hardened runtime and a secure timestamp, the
  notarization ticket is stapled, and `spctl` reports "accepted,
  source=Notarized Developer ID". Apple's log for the first accepted
  submission lists no issues.
- The README and the cask no longer explain how to open a blocked app.

# Validation — 2026-10-25 (Claude Code signed out)

- Claude monitoring stopped: Claude Code 2.1.292 was signed out
  (`claude auth status --json`: `loggedIn: false`), and its saved limits were
  three days old. Signed out, `get_usage` answers `rate_limits_available:
  false` and `subscription_type: null`, the same as an account without plan
  limits, so the app said "no plan limits" and backed off for up to an hour.
- When `get_usage` reports no plan limits, the app now asks
  `claude auth status --json`. Signed out, it shows "Sign in to Claude Code:
  run claude auth login" and checks again every five minutes, so the card
  returns within minutes of signing in. An API-key account still shows "no
  plan limits" and backs off as before.
- The Mac was also running the local 0.1.13 build left in `dist/` instead of
  the installed 0.1.14: that copy never relaunches into updates. It was
  removed and unregistered from Launch Services.
- `swift test`: 295 tests pass.

# Validation — 2026-10-02 (review fixes: alerts permission, shutdown race, wedged CLI)

- Static review of the whole tree (no Swift toolchain on the review machine).
  Three real faults fixed:
  - Closing the welcome page without "Get started" completed onboarding but
    never asked macOS for notification permission, and alerts start on, so
    every alert was dropped silently. The monitor now asks once alerts are
    on and onboarding is complete, whichever comes last.
  - A `ManagedProcess.shutdown()` queued while the first launch was in
    flight could see `start()` finish first and take the failed-launch path:
    no SIGTERM, no confirmed exit, child unobserved. The shutdown now
    terminates the recorded child like any other.
  - `ClaudeUsageCommand` only sent SIGTERM on timeout; a CLI that ignored it
    blocked `waitUntilExit` and with it every later query and poll. SIGKILL
    follows after a 5 s grace period.
- New tests: `testAsksForPermissionOnceTheWelcomePageIsDoneEvenWithoutGetStarted`,
  `testShutdownQueuedBehindACompletedLaunchStillTerminatesTheChild`,
  `testACLIThatIgnoresSIGTERMIsKilledAfterTheGracePeriod`.
- CI on macos-26 (PR #3, commit 0dd61ee): build, `swift test` (292 tests,
  0 failures; the 289 existing plus these 3) and
  `./Scripts/verify-resilience.sh` all pass. The first run failed only
  because the new shutdown test did not compile (a missing initializer
  argument), fixed in that commit.

# Validation — 2026-10-01 (README GIF, English dates, forecast wording)

- Claude's reset times jitter by fractions of a second between readings, so
  the same weekly reset showed as 1:00 in one reading and 12:59 in the next.
  They are now rounded to the minute.
- In English, two long reset dates in a row of three gauges ran into each
  other ("Thu 8, 12:59 AMThu 8, 12:59 AM"). A date that does not fit its
  column now shrinks slightly, like the gauge titles; Spanish is unchanged.
- The forecast line reads as a sentence: "Session: runs out by 8:07 PM at
  this pace" and "Sesión: a este ritmo se agota a las 20:07" ("a la 1:05",
  "el jue 14:00" on another day).
- The README GIF was recorded from the real app (a local build with these
  fixes, in English) over a plain gradient, without the cursor, using
  ScreenCaptureKit, and converted with `Scripts/make-readme-gif.swift`.
- `swift test`: 289 tests pass. `./Scripts/verify-resilience.sh`: 12 checks
  pass.

# Validation — 2026-10-01 (Claude limits never refreshed)

- `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1` (added in 0.1.7) stops Claude
  Code from fetching plan limits: with it, `get_usage` kept returning the
  same saved reading for 50 minutes (and `null` once the reading was gone),
  so new use, for example of Fable, never showed. Without it, the same query
  fetched fresh limits at once (saved 0.0 minutes earlier): session 58 %,
  week 14 % and the Fable weekly row at 4 %.
- Queries now disable only auto-update, telemetry and error reporting.
- `swift test`: 287 tests pass.

# Validation — 2026-10-01 (Claude limits expire while idle)

- Root cause of the missing Claude usage: `get_usage` returns only the limits
  Claude Code already holds; after hours without use it answered
  `rate_limits: null` three times in a row, while the text `/usage` command
  fetched them (session 21 %, week 9 %). Right after it, `get_usage` returned
  data with every flag combination, including the app's.
- Fix: on an empty answer, run `/usage` with the same isolation (0 tokens,
  0 turns, about 0.4 s) and ask again, at most every 20 minutes. Live test
  against the real account returned session and weekly windows.
- `swift test`: 287 tests pass.

# Validation — 2026-10-01 (stuck panel, Claude throttling, expired Codex sign-in)

- Found in real use after 12 hours: the panel stayed "open" in the model
  after the system removed it during display sleep, so taps did nothing;
  Claude's usage service returned `rate_limits: null` (shown as "no plan
  limits"); Codex's backend rejected an invalidated sign-in (shown as
  "couldn't read usage").
- Fixes: open/close checks the panel is really on screen and the panel closes
  on screen lock and display sleep; Claude polls every 5 minutes with
  doubling backoff and reports empty answers as temporary; polling checks
  the real lock and display state each cycle; rejected sign-ins map to
  "sign in again" with the exact command.
- Verified with a packaged build: reopen opens the panel, a second reopen
  keeps it open, activating another app closes it, reopen opens it again;
  the Codex card reads "Codex sign-in expired: run codex login".
- `swift test`: 285 tests pass; timing-sensitive suites passed five runs.

# Validation — 2026-10-01 (welcome, no-setup Claude, single provider)

- Removed the empty placeholder Settings window by running on AppKit
  directly; reopening the app now shows the usage panel (checked with a
  packaged build: a reopen added the details panel, no other window).
- Removed the optional Claude status line bridge. On launch the app deletes
  the status line older versions added (both formats) and its record, never
  a user's own status line or an unreadable settings file.
- Providers whose CLI is not installed get no card; with none installed a
  welcome card explains what to install.
- One-time welcome page; new installs default to the available percentage.
- `swift test`: 271 tests pass; resilience checks pass.

# Validation — 2026-09-30 (alerts, login, update relaunch, battery)

- `swift test`: 277 tests pass; the timing-sensitive suites (refresh power,
  alert monitor, resilience) passed six consecutive runs. Resilience runner
  passes.
- Update relaunch, end to end: a packaged 0.1.90 build was running when its
  bundle was replaced by 0.1.91 (as `brew upgrade` does). 57 s later the old
  process had exited and 0.1.91 was running from the same path; one Codex
  app-server remained. The installed app and `~/.claude/settings.json` were
  untouched by the test copy.
- Claude `get_usage` still returns every limit with
  `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1` and `DISABLE_AUTOUPDATER=1`.
- The guarded status line command exits 0 with no output when the app is gone.
- Flat renders checked: settings with the new system section, and the reset
  countdown pill in edge and notch positions.
- Not verified live: registering the login item and posting a notification
  (both need the user's approval in the real app).

# Validation — 2026-09-26 (Liquid Glass redesign, plan coverage)

- Redesign with Liquid Glass (macOS 26+; system material fallback on 14–25):
  glass side pill, black notch pill, glass panel with a card and ring gauges
  per provider, native settings controls. Official Claude mark from Simple
  Icons 16.32.0. Layout checked with flat renders; the user reviewed the real
  glass on their Mac.
- Live data: Codex (Pro Lite) reports only a weekly window, shown next to a
  "No limit" session slot. Claude reports session, weekly and a Fable weekly
  limit through `limits` rows; all three are shown.
- Codex named buckets become scoped windows; missing-data cards now say
  whether the CLI is missing, not signed in, or the account has no plan limits.
- `swift test`: 256 tests pass; resilience checks pass.
- Not covered: credits and dollar spend caps (not shown), unknown future
  limit kinds (skipped).

# Validation — 2026-09-26 (Claude provider)

- `swift test`: all tests pass, including new bridge, provider, settings
  installer and active-provider tests with synthetic status line input.
- The compiled executable in `--claude-statusline` mode stored only rate limits
  and printed `5h 13% · 7d 40%`; about 10 ms per run once warm (240 ms cold).
- Rendered pill, usage panel with both providers and settings with synthetic
  data at 2x; the Claude row and sections fit the panel.
- The Claude desktop app does not run status line commands: with the bridge
  installed, no record was written during desktop sessions. Added the CLI
  `get_usage` query, which covers every surface: against the real account it
  returned 28 % session and 5 % week in about 2 s, used no tokens, printed
  nothing to stderr and created no session files.
- Not verified yet: automatic switching during real use.

# Validation — 2026-09-26 (review fixes)

Toolchain: Xcode with Apple Swift 6.4. Earlier entries below are historical;
their XCTest limitation no longer applies.

## Passed

- `swift test`: 231 tests, 0 failures, no compiler warnings. The process and
  JSON-RPC suites passed five consecutive runs.
- `./Scripts/verify-resilience.sh`: every scenario passes, including 768 geometry
  cases and 30 adaptive-notch cases. The script now selects the native build
  system on toolchains that default to swiftbuild.
- `./Scripts/package-app.sh`: release build, Info.plist lint and ad hoc signature.
- Regression tests added for each fix:
  - stdin backpressure resumes after `EAGAIN` (aborted with "Incorrect actor
    executor assumption" before the fix);
  - server-initiated JSON-RPC requests get a `-32601` reply and the session stays up;
  - a child exit is reported when a descendant keeps stdout open;
  - the Codex provider is replaced when the executable moves, and never relaunches
    after shutdown;
  - usage between 99 and 100 % rounds to 99 so quota is never shown as exhausted early;
  - reset labels, window titles, date locale and past-reset detection.

## Not verified

- The release workflow's signing and notarization steps have not run: they need
  Developer ID and App Store Connect secrets.
- Pausing the auto-hide timer (pinned details, open menus, sleeping displays) and
  skipping redundant tab animations were not exercised in a physical UI session.

# Validation — 2026-09-05

## Passed

- Debug and release builds with Swift 6; local app signature and Info.plist verification.
- Shared standalone regression scenarios (`./Scripts/verify-resilience.sh`):
  failed startup, transport/timeout/remote errors, stale-data preservation,
  cleanup failure, shutdown during recovery, and no authentication restart loops.
- Cancellation regression: a synthetic in-flight request closes its transport;
  the next refresh now retires the client and succeeds immediately. The new test
  failed with a transport error before the fix and passes afterward. Cancelling
  a queued fetch also passes without retiring the healthy client.
- Synthetic `NSWorkspace` sleep/wake notifications: polling pauses, old data becomes
  stale, wake refreshes usage, polling resumes, and stopping removes observers.
- 768 geometry combinations: left/right/top positions, four panel heights, notch/no-notch,
  positive/negative display origins, small displays, 75–150% sizes, and 1x/2x pixel scales.
  Checks include flush side attachment, inset notch width and background overlap,
  content below the camera, and equal visible gaps.
- Real installed Codex CLI: a dedicated verification subprocess was terminated;
  the last valid snapshot stayed stale and a new app-server recovered live usage.
  The replacement process shut down normally. No account payloads were saved.
- Packaged app opened live Codex details during a temporary native fullscreen-window
  check. The temporary app was closed afterward. This is not an exhaustive check
  of every application's fullscreen behavior.
- Notarization preflight rejects an ad-hoc build before submitting anything to Apple.
- Native UI session: opened details, refreshed live usage, opened settings,
  selected all three positions, exercised size limits (75% and 150%), switched
  English/Automatic, toggled auto-hide, closed details with Escape, and used the
  context menu to quit. Rebuilt the local release app and reopened it; live usage
  returned and original preferences persisted (right, 85%, Automatic, auto-hide off).
  These actions do not establish pixel-perfect placement across all configurations.

## Blocked or not physically verified

- `swift test`: `no such module 'XCTest'`. Only Command Line Tools are installed.
  The standalone scenarios pass, but the full existing XCTest suite has not run.
- No valid code-signing identities are installed. Developer ID signing and actual
  notarization have not run. The current `.app` is signed for local use only.
- Monitor hot-plug/clamshell transitions are handled in code; geometry is verified
  synthetically, not by physically attaching or disconnecting displays.
- Sleep/wake is simulated through the notification center; the Mac was not put to sleep.
- Continuous pointer-only hover/reveal transitions, reduced-motion animations,
  and Space changes were not exhaustively tested in the native UI session.
- Two existing no-op-cast warnings remain in the unused v26 surface renderer.

## Black edge UI revision

- User explicitly authorized this visual revision. The old v26 views are unchanged.
- Removed branding inside the panel, blue surfaces, segmented pill meter, hover
  opening, and the separate settings window. Settings and usage share one
  status-level NSPanel. Clicking the pill toggles usage; close/back are explicit.
- Native checks with VS Code raised: opened usage, switched to settings in the
  same panel, changed all positions without dismissing settings, changed language,
  toggled auto-hide, and exercised 75%/150% sizing. Cancelling the context menu
  with the pointer on the pill left details closed; clicking opened them.
- Surface and window bounds now match. Top position directly meets the notch,
  spans its width, and uses the same scaled 8-point gap as the sides.
- Visual iteration enlarged the percentage/ring, added session/week context,
  differentiated stale data with a dashed ring, and reduced settings height from
  344 to 304 points to remove excess bottom space.
- Synthetic ImageRenderer review found no text clipping in two-quota/stale and
  unavailable states. Native AppKit settings controls do not render through
  ImageRenderer; those were inspected in the running app instead.
- Final release rebuild, local signature and live quota passed. Original settings
  persisted: right, 85%, Automatic, auto-hide off. A real Cmd-Tab application switch
  closed the panel. Global outside-click handling now closes directly, and key-loss
  / workspace activation notifications also dismiss it. Background clicks targeted
  at VS Code through the automation tool did not reliably produce that focus loss;
  physical outside-click dismissal is still a manual verification item.

## Notch-specific investigation

Apple's AppKit documentation says `auxiliaryTopLeftArea` and
`auxiliaryTopRightArea` are the unobscured top corners in global screen
coordinates, while `safeAreaInsets.top` describes the obscured top distance.
The implementation derives the bridge from those values at runtime instead of
assuming one MacBook size. Source: [Apple's `auxiliaryTopRightArea` documentation](https://developer.apple.com/documentation/appkit/nsscreen/auxiliarytoprightarea-gr2n).

The bridge uses the complete detected notch rectangle, including its X origin
and bottom edge. A direct AppKit read on this Mac returned screen 1512×982pt,
backing scale 2, and notch (x:663, y:950, width:185, height:32). Its
black background overlaps the camera area by 8 physical points and its lower
corners remain rounded. Apple does not expose the hardware corner radius, so the
runtime AppKit rectangles remain the source of truth. The overlap does not grow
with the content scale.
The visible content remains 36pt high before scaling, entirely below the camera;
the detail retains its 8pt scaled gap. Side geometry is unchanged.

The preceding revision incorrectly placed most of the content above y:950,
inside the camera. Its tests repeated that mistake. A new regression assertion
failed against that revision before the fix. The corrected content occupies
y:923...950 at 75% scale; only black padding occupies y:950...958. AppKit's Y axis
points up: [Apple's coordinate-system documentation](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/CocoaDrawingGuide/Transforms/Transforms.html).
The incorrect scale cap based on camera height has been removed. Screen changes,
wake and Space changes already trigger runtime geometry refresh.

Native checks: quit the previous process, launched the packaged executable, opened
details/settings, toggled the percentage preference, inspected settings without
footer clipping, and exercised 75% and 100% sizes. Restored Notch/Arriba, 75%,
Automatic, auto-hide off and available percentage. Both switches now use the same
matte panel style with accessible toggle semantics. Ring and bar fill follow the
selected percentage; color still represents remaining-quota urgency.
App-window captures do not establish the full physical corner contour; other
MacBook geometries are covered by synthetic tests, not physical-device tests.

Validation: debug and release builds passed; the independent resilience runner
passed, including 768 geometry combinations and 30 additional cases checking
content/camera separation, varying cutout sizes, offset centers and 75–150% scale.
`swift test` was attempted but cannot compile because this toolchain lacks XCTest.
The two pre-existing Core Animation cast warnings remain in the untouched v26 view.

Changed files in this revision:

- `Sources/UsageIslandPrototype/UI/CodexEdgeView.swift`
- `Sources/UsageIslandPrototype/UI/AppearanceSettingsView.swift`
- `Sources/UsageIslandPrototype/Window/CodexEdgeWindowController.swift`
- `Sources/UsageIslandPrototype/Window/EdgeWindowGeometry.swift`
- `Sources/UsageIslandPrototype/App/UsageIslandApp.swift`
- `Tests/UsageIslandPrototypeTests/ResilienceScenarios.swift`
- `Scripts/verify-resilience.swift`
- `README.md`, `Docs/VALIDATION.md`, `Docs/HANDOFF.md`

### Design critique and remaining checks

The hierarchy is clearer and settings no longer leave the usage surface. The
period label gives the ring useful context. At 75%, secondary text remains small;
100% is more comfortable for reading. A black attached pill intentionally has less
contrast against dark content; the detail retains a faint outline. Physical display
changes, reduced-motion behavior, and a full multi-app/fullscreen matrix still need
hardware checks. Geometry assertions establish spacing; isolated window screenshots
do not prove the whole desktop composition is perfect.

## Logo pill and navigation refinement

- Codex logo now sits inside the usage ring, with the used percentage below it in
  both side and notch positions. Ring color uses remaining-quota thresholds:
  >50% green, >25% yellow, >10% orange, <=10% red. Stale rings remain dashed.
- Opening the pill requests a refresh unless already connecting. Minute polling
  continues independently of visibility. Edge hover reveals the hidden pill only.
- SwiftUI animates page opacity/offset and surface height over 240 ms, inside a
  stable host. Top alignment preserves the visible notch gap. Reduce Motion uses
  immediate transitions. Back and close now have larger targets; Back has a label.
- Closing preserves the settings page until fade-out and orderOut finish. A
  generation token rejects old close completions after rapid reopening. Synthetic
  regressions cover that lifecycle and all remaining-quota color boundaries.
- Native testing caught and fixed settings clicks classified as outside clicks:
  local events now use their receiving window instead of a later cursor location.
- Native checks: live quota/ring color, opening starts refresh (refresh control
  disabled while connecting), settings, Back, close from settings, reopening,
  and logo/percentage layout in the notch. Screenshots inspect settled frames;
  lifecycle tests verify reset timing, not frame-by-frame animation smoothness.
- Debug/release and local signature pass; resilience runner passes including 768
  geometry cases, now also checking visible surfaces within the stable host.
  Full XCTest remains unavailable because the Mac lacks XCTest.
- Files for this refinement: `UI/CodexEdgeView.swift`,
  `Window/CodexEdgeWindowController.swift`, `Window/EdgeWindowGeometry.swift`,
  new `Window/EdgePanelNavigation.swift` (under `Sources/UsageIslandPrototype`),
  `Tests/UsageIslandPrototypeTests/ResilienceScenarios.swift`, `ResilienceTests.swift`
  in the same test directory, `Scripts/verify-resilience.swift`, and these docs/README.

## Complete public-release verification

1. Physically check sleep/wake, screen unplug/replug, clamshell, and fullscreen on
   target hardware, preserving the current design.
2. Configure the signing and notarization secrets listed in README.md.
3. Follow the public-distribution commands in README.md. Distribute only after
   notarization acceptance, staple validation, and Gatekeeper assessment succeed.
