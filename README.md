# Usage Island

[![CI](https://github.com/LikanLabs/UsageIsland/actions/workflows/ci.yml/badge.svg)](https://github.com/LikanLabs/UsageIsland/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/LikanLabs/UsageIsland?color=blue)](https://github.com/LikanLabs/UsageIsland/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)](https://www.apple.com/macos/)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

**Your Codex and Claude Code limits, always one glance away.**

<p align="center">
  <img src="Docs/demo.gif" width="347" alt="Clicking the Usage Island pill on the right edge of the screen opens a glass panel with Codex and Claude Code usage rings, including Claude's Fable weekly limit.">
</p>

Usage Island is a small native macOS app that sits beside the MacBook notch
(or on the left or right edge of the screen) and shows how much of your
subscription limits you have left:

- **Codex**: 5-hour session and weekly limits, plus any separately named
  limit your plan has. Plans without a 5-hour limit show "No limit".
- **Claude Code**: 5-hour session, weekly and per-model weekly limits (for
  example "Fable week"), the same numbers `/usage` shows.

The pill shows the tool you are using right now. Click it to see both tools,
with reset times.

No account, no server and no telemetry. Usage Island reuses the Codex and
Claude Code CLIs you already have signed in and never reads their credentials.
In practice:

- **No Keychain prompts.** It never asks for your password, because it never
  touches the tokens the CLIs store.
- **No tokens spent.** Reading your limits sends no prompt to any model.
- **No throttling.** It asks Claude Code at most every five minutes and waits
  longer after a failure, so the usage service does not lock it out.
- **Only official numbers.** The percentages are the ones the CLIs report.
  When a reading is old, the app says so instead of estimating.

## Contents

- [Install](#install)
- [Update](#update)
- [Use](#use)
- [How it gets your usage](#how-it-gets-your-usage)
- [Uninstall](#uninstall)
- [Troubleshooting](#troubleshooting)
- [Development](#development)
- [Releases](#releases)

## Install

Requirements: macOS 14 or later, plus the
[Codex CLI](https://github.com/openai/codex) and/or
[Claude Code](https://code.claude.com/docs) installed and
signed in.

```sh
brew tap LikanLabs/tap
brew trust --cask likanlabs/tap/usage-island
brew install --cask usage-island
open -a "Usage Island"
```

Recent Homebrew versions install casks from third-party taps only once you
trust them; `brew trust` does that for this cask alone. If your Homebrew
says `trust` is an unknown command, skip that line.

The app runs in the background; you can close Terminal. You can also open it
from **Applications** in Finder. The first time, the panel opens on a short
welcome page that shows which tools it found and lets you pick the position,
open at login and alerts.

### First launch

Releases are signed with a Developer ID and notarized by Apple, so macOS
opens Usage Island like any app downloaded from the internet: the first
time it asks you to confirm, and you click **Open**. The signature carries
the name of IGNITE SPA, the company behind LikanLabs.

Versions before 0.1.16 were not notarized. If macOS blocks one of them,
update with `brew upgrade --cask usage-island`.

## Update

```sh
brew update
brew upgrade --cask usage-island
```

Usage Island notices the new version within a minute and reopens on it by
itself (it waits if the panel is open).

## Use

| Action | What happens |
| --- | --- |
| Click the pill | Opens the panel with every tool's usage and refreshes it |
| Drag the pill up or down | On the left or right edge, moves it; it stays where you leave it, and the panel opens beside it |
| Refresh button | Updates now; Claude can be read every five minutes, so before then it says when the next reading comes ("Next reading in 3 min") and reads it then |
| Gear | Settings: position, auto-hide, available or used %, which tools to show, language, size, open at login, alerts |
| Right-click the pill | Refresh or quit |
| Escape or click outside | Closes the panel |

**Reading the ring.** The percentage and the ring show the same value. The
color follows how much quota is left: green above 50 %, yellow above 25 %,
orange above 10 %, red below.

**Which tool the pill shows.** The one you used most recently: Claude as soon
as Claude Code reports new usage, and Codex when its usage rises. When nothing
has changed since launch, it shows the tool with the least quota left. The
pill shows one limit: the 5-hour window when the plan has one, otherwise the
weekly limit. When the weekly limit is nearly used up (10 % or less left, and
less than the session), the pill shows it instead, because it is what stops
you. Under the percentage, the pill shows how long until that limit is back
to 100 %, such as "1h 48m", or its name (**5 hours**, **weekly**) while none
of it is used. When the shown limit is used up, the time left until it resets
takes the place of "0%".

**Reset times.** Under a day away, each ring shows the time left and the clock
time, such as "1h 48m · 16:40"; further away, the day and time.

**Will it last?** While you are using a tool, its card adds a one-line
estimate from your last half hour: "Session: runs out by 16:40 at this pace",
or "At this pace it lasts until the reset". It is only an estimate from the
official percentages; it disappears when you stop.

**Notes.** A card adds a line for what its tool reports besides the rings:
how many saved Codex resets you have and when the next one expires ("3 saved
resets · next one expires Nov 30"), a Codex workspace that is out of credits
or at its own limit, and, during its last three days, when your Claude Code
sign-in ends, so you can run `claude auth login` before readings stop.

**Show.** When both tools are installed, **Show Codex** and **Show Claude**
in settings hide either one: it loses its card, the pill and its alerts, and Usage
Island stops asking its CLI. One always stays shown.

**Alerts.** With **Alert when running low** on (the default), you get a macOS
notification when a limit drops to 20 %, 10 % and 0 % left, when a limit that
had run low resets, and when a limit resets well ahead of schedule. When a
limit that stops all work runs out, the alert also says how much the other
tool has left. Alerts are local; nothing is sent anywhere.

**Open at login.** Turn it on in settings so Usage Island starts after a
restart.

**Battery.** Polling pauses while the screen is locked or the displays sleep,
and slows down in Low Power Mode. The Claude query runs with Claude Code's
update checks, telemetry and error reports turned off.

**Old readings.** If a refresh fails, the last value stays on screen with a
dashed ring and a "last known usage" note; it is never replaced by a made-up
number. Once a window's reset time has passed, the old value is shown as "—".

## How it gets your usage

**Codex.** The app starts `codex app-server` from your installed Codex CLI and
asks it for the rate limits over JSON-RPC, once a minute and whenever you open
the panel. The CLI uses its own sign-in.

**Claude Code.** Every five minutes, and when you open the panel, the app asks
the installed `claude` CLI for its structured `/usage` data. If Claude Code
has no fresh limits to report (after a while without using it), the app runs
the local `/usage` command once to fetch them, at most every 20 minutes. The query runs
isolated (`--restricted`, no MCP servers, no tools, no saved session), sends
no prompt and uses no tokens. The numbers come from your account, so they
include the terminal, the Claude desktop app and claude.ai. About once an
hour it also runs `claude auth status --json` to learn when your sign-in ends
(Claude Code 2.1.318 or later says so; older versions are asked once a day).

There is nothing to connect: if `codex` or `claude` is installed and signed
in, Usage Island finds it. If you only use one of them, you only see that one.

## Uninstall

```sh
brew uninstall --zap --cask usage-island
```

`--zap` also removes the app's preferences.

## Troubleshooting

| You see | Try |
| --- | --- |
| "Codex CLI is not installed" / "Claude Code is not installed" | Install the CLI; the app finds it in the usual locations |
| "Codex sign-in expired" | Run `codex login` in Terminal |
| "Sign in to Claude Code" | Run `claude auth login` in Terminal; the card comes back within a minute |
| "This account has no plan limits" | You are signed in with an API key or pay-as-you-go billing; plan limits exist only for subscriptions |
| "Couldn't read usage" | Usually temporary; click refresh |
| An old value with a dashed ring | The last refresh failed; click refresh or check your connection |
| The app does not open | See [First launch](#first-launch) |
| "Refusing to load cask … from untrusted tap" | Run `brew trust --cask likanlabs/tap/usage-island`, then install again |

## Development

Requirements: macOS 14 or later and full Xcode (Swift 6).

```sh
swift run UsageIslandPrototype        # run from source
swift test                            # unit and integration tests
./Scripts/verify-resilience.sh        # recovery, sleep/wake and geometry scenarios
./Scripts/package-app.sh              # build dist/Usage Island.app for this Mac
```

Tests use synthetic provider responses only. Read [AGENTS.md](AGENTS.md)
before contributing: it covers the approved design, architecture boundaries
and the data and privacy rules.

## Releases

Pushing a tag such as `v0.1.5` runs the release workflow:

1. Runs `swift test` and the resilience checks.
2. Builds a universal (Apple Silicon and Intel) app, signs it with the
   Developer ID and has Apple notarize it, waiting up to five hours and
   through dropped connections, then zips it and publishes the ZIP and its
   SHA-256 to the GitHub release. Re-running a tag replaces them.
3. Updates the cask in [LikanLabs/homebrew-tap](https://github.com/LikanLabs/homebrew-tap)
   with the new version and checksum, using
   [`Distribution/homebrew/Casks/usage-island.rb`](Distribution/homebrew/Casks/usage-island.rb)
   as the template.

The manual **Notarization status** workflow lists Apple's recent
notarization submissions and shows the details and log of one.

Repository secrets:

| Secret | Enables |
| --- | --- |
| `HOMEBREW_TAP_TOKEN` | Step 3. A fine-grained token with **Contents: read and write** on `LikanLabs/homebrew-tap` only |
| `DEVELOPER_ID_CERTIFICATE_P12` | Developer ID signing: base64 of the exported `.p12` |
| `DEVELOPER_ID_CERTIFICATE_PASSWORD` | Password of that `.p12` |
| `DEVELOPER_ID_IDENTITY` | e.g. `Developer ID Application: Name (TEAMID)` |
| `NOTARY_API_KEY_P8` | Notarization: contents of an App Store Connect API key |
| `NOTARY_API_KEY_ID` | That key's ID |
| `NOTARY_API_ISSUER` | The App Store Connect issuer ID |

Without signing secrets the app is signed ad hoc. Without `HOMEBREW_TAP_TOKEN`
the tap must be updated by hand (see
[Distribution/homebrew](Distribution/homebrew/README.md)). Locally,
`./Scripts/notarize-app.sh <keychain-profile>` notarizes a build made with
`USAGE_ISLAND_SIGNING_IDENTITY` set.

## License

Usage Island is released under the [MIT License](LICENSE). The OpenAI mark is
from [Simple Icons](https://simpleicons.org) (CC0); see
[Assets/OpenAI](Assets/OpenAI).
