---
status: not-started
phase: 1
updated: 2026-11-29
---

# Plan 002: Show the host when printing needs attention

Priority P1. Small effort. Low fix risk. Operations. No dependencies. Planned at `17e3452`.

## Goal

Let the host see a print hold from the guest screen while check-in continues.

## Context and decisions

`App/JobManager.swift:26-27` separates check-in readiness from printer setup:

```swift
var canSubmit: Bool { keyConfigured && storageProblem == nil }
var printerConfigured: Bool { printerURL != nil }
```

`App/JobManager.swift:118-125,138-146` holds print work when there is no printer or printing is paused, and pauses after a print error. `App/CheckInView.swift:84-91` shows a gear and a `TEST MODE` label, but no print status. Follow the existing small label and `Theme.brass`. `DESIGN.md:10-14` keeps one primary guest action and resets the form after submission. `README.md:96-102` requires a way to pause AirPrint while the host uses USB fallback. Keep these behaviors.

## Scope and drift check

Modify `App/CheckInView.swift`, and `App/JobManager.swift` only if a computed status is needed there. Update the 002 status in `plans/README.md`. Before editing, run `git diff 17e3452 -- App/CheckInView.swift App/JobManager.swift`. Stop on unexpected changes to the masthead, derived states or print rules. Keep Settings, test mode controls, confirmation text and queue behavior unchanged. Do not commit or push unless asked.

## Phase 1: Add the status near Settings [PENDING]

1.1 Show one compact status immediately beside the Settings gear. Derive it from current manager values; do not save new state. Use this precedence:

| Condition | Label |
| --- | --- |
| Test mode is on | Keep `TEST MODE` as the only status |
| No selected printer | `No printer selected` |
| Printing is paused and a non-test job needs print review | `Printing paused · check printer` |
| Printing is paused | `Printing paused` |
| Printing is available and an older job still needs review | `Check printer` |
| Otherwise | No label |

Treat `.needsReview` and `.failed` as needing print review, as Settings does in `App/SettingsSheet.swift:103-107`. Do not label normal sending or waiting as a problem. Keep the existing gear as the action, so the host can find details in Settings.

**Verify:** Run the simulator build command below. It exits 0. `git diff -- App/JobManager.swift App/CheckInView.swift` shows only status derivation and display changes.

## Phase 2: Check the host and guest behavior [PENDING]

2.1 From the repo root, set `SCRATCH` to a temporary directory and run:

```sh
xcodebuild -project AlterEgo.xcodeproj -scheme AlterEgo -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$SCRATCH/xcode" \
  CODE_SIGNING_ALLOWED=NO -quiet build
git diff --check
```

2.2 Run on an iPad simulator from Xcode. On a fresh setup, see `No printer selected`. Toggle Test mode on and see only `TEST MODE`. Turn it off and see the previous warning. On the event iPad, select the printer, toggle Pause printing, and compare each label with the table. Run a normal consenting check-in while paused: the form resets, the card reaches ready, and there is no AirPrint submission. During the planned printer interruption rehearsal, compare the review label against Settings and confirm it clears after the host resolves the review and resumes printing.

**Done:** Both commands exit 0. Each observation matches, the status fits in portrait and landscape, and the index records any device check that could not run. Do not add a test target.

## Stop and report

Stop if the label would change queue behavior, hide the gear, or require a new settings screen. Report a failed build that persists after a correction. Record missing hardware as pending; do not claim that the printer check passed.

## Maintenance

If a new print state needs host action, update this label and the Settings status together. Keep the distinction between a print hold and a check-in hold.
