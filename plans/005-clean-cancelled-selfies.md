---
status: not-started
phase: 1
updated: 2026-11-29
---

# Plan 005: Retry selfie cleanup for cancelled jobs

Priority P2. Small effort. Low fix risk. Privacy. Integrate after 001 because both edit `JobStore.swift`. Planned at `17e3452`.

## Goal

Remove a cancelled job's leftover selfie on the next launch without deleting selfies still needed for retries.

## Context and decisions

`App/JobManager.swift:155-159` saves `.cancelled` for generation and printing, then attempts raw selfie deletion:

```swift
job.generation = .cancelled; job.printing = .cancelled
if update(job), let store { try? FileManager.default.removeItem(at: store.file(id, "selfie.jpg")) }
```

If the app exits between those operations or deletion fails, the selfie remains. After manifest recovery, `Core/Sources/AlterEgoCore/JobStore.swift:33-37` only cleans up ready jobs:

```swift
if job != previous { try save(job) }
if job.generation == .ready { try? FileManager.default.removeItem(at: file(id, "selfie.jpg")) }
```

Keep that ordering and use generation state to decide. A print cancellation does not mean generation was cancelled. `README.md:104-110` explains why failed jobs need their selfies.

## Scope and drift check

Modify only `Core/Sources/AlterEgoCore/JobStore.swift` and the 005 status in `plans/README.md`. Run `git diff 17e3452 -- Core/Sources/AlterEgoCore/JobStore.swift` first. Staging from 001 is expected. Stop if the manifest recovery and cleanup block no longer matches the excerpt. Keep app-level cancellation, artifacts other than `selfie.jpg`, print states and manifests unchanged. Do not commit or push unless asked.

## Phase 1: Clean up after committed cancellation [PENDING]

1.1 In `JobStore.load`, after decode, ID validation, recovery and any manifest save, use the existing best-effort removal for `.ready` or `.cancelled` generation. Keep it idempotent if the file is absent. Do not turn deletion errors into store warnings that could block all jobs.

**Verify:** Run the scratch probe below. A cancelled job loses its selfie on load. Queued and failed jobs keep theirs. Logging or copying the selfie is unnecessary.

## Phase 2: Check preservation and retry [PENDING]

2.1 Run from the repo root with `SCRATCH` set to a fresh temporary directory:

```sh
swift run --package-path Core --scratch-path "$SCRATCH/build" alter-ego generate \
  --name Alex --fact 'I collect mechanical watches' --selfie Fixtures/test-artwork.jpg \
  --out "$SCRATCH/demo" --demo
xcodebuild -project AlterEgo.xcodeproj -scheme AlterEgo -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$SCRATCH/xcode" \
  CODE_SIGNING_ALLOWED=NO -quiet build
git diff --check
```

**Verify:** All commands exit 0 and the demo produces `"$SCRATCH/demo/card.jpg"`.

2.2 Create a scratch Swift `@main` program and separate temporary job roots outside the checkout. Compile with `swiftc Core/Sources/AlterEgoCore/*.swift "$SCRATCH/Probe.swift" -o "$SCRATCH/probe"` and run `"$SCRATCH/probe"`. Use `JobStore.create` with fake selfie bytes for four jobs: cancelled generation and printing, queued generation, failed generation, and failed generation with cancelled printing. Call `load` twice. Each run must return all four jobs without warnings and only the cancelled generation job must lose its selfie. Copy the demo JPEG into a separate ready job's `card.jpg`. Check that its leftover selfie still gets deleted. Compare manifest bytes before and after for these unchanged states.

**Done:** All commands and the probe exit 0, only scoped files changed, and the index records the result.

## Stop and report

Stop if the plan would remove selfies from failed or queued work or remove anything from a job whose manifest cannot be decoded. Report any gate that still fails after a correction.

## Maintenance

Keep immediate deletion in the cancellation action. Startup is its fallback. Add a terminal state to cleanup only if the state cannot need the selfie for a later retry.
