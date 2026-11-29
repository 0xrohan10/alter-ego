---
status: not-started
phase: 1
updated: 2026-11-29
---

# Plan 001: Publish only complete jobs

Priority P1. Medium effort. Medium fix risk. Correctness. No dependencies. Planned at `17e3452`.

## Goal

Keep an interrupted new check-in from blocking unrelated jobs after restart.

## Context and decisions

In `Core/Sources/AlterEgoCore/JobStore.swift:11-19`, `create` makes the directory that startup scans, then writes the two files:

```swift
let dir = directory(job.id)
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
do {
    try selfie.write(to: file(job.id, "selfie.jpg"), options: .atomic)
    try save(job)
```

`JobStore.load()` scans visible UUID folders and warns if `job.json` is missing or invalid. `App/JobManager.swift:29-37,103-105` treats every warning as a storage problem and stops the queue. `add` calls `create` synchronously, then appends the job and pumps the queue (`App/JobManager.swift:91-97`). Keep this order. Follow `JobStore.save` for atomic writes and JSON formatting. Keep the documented stop for damaged published jobs (`README.md:83-94`).

## Scope and drift check

Modify only `Core/Sources/AlterEgoCore/JobStore.swift` and the 001 status in `plans/README.md`. Keep the job format, directory layout for published jobs, job manager, print recovery and CLI unchanged. Run `git diff 17e3452 -- Core/Sources/AlterEgoCore/JobStore.swift` first. Stop if the relevant code has changed. Do not commit or push unless asked.

## Phase 1: Change how new jobs become visible [PENDING]

1.1 In `create`, create a hidden staging folder under `root` using a fresh UUID and an exact prefix, such as `.new-job-`. Use a destination-specific private manifest writer shared by `create` and `save` so both write identical JSON. Write `selfie.jpg` and `job.json` atomically into staging, then move the whole folder to `directory(job.id)` on the same filesystem. The move is the last throwing operation on success. On failure, remove only the staging folder and rethrow the original error. A destination that already exists must remain untouched.

**Verify:** Run the scratch Swift probe described below. Successful creation leaves one UUID folder with both files. A duplicate create throws and leaves the original files byte-for-byte unchanged.

1.2 In `load`, remove abandoned staging folders that match the exact prefix and a valid UUID suffix. Only remove real directories. Keep cleanup best effort. Enumerate hidden items for cleanup only; retain the visible UUID scan for published jobs. Keep cleanup at startup, before any job can be created by `JobManager`.

**Verify:** Extend the same scratch probe with the startup cases below. An abandoned stage does not produce a warning. A published UUID folder with a missing manifest still produces a warning.

## Phase 2: Check recovery [PENDING]

2.1 Use a temporary directory outside the checkout for a scratch `@main` Swift program and its binary. Compile it with `swiftc Core/Sources/AlterEgoCore/*.swift "$SCRATCH/Probe.swift" -o "$SCRATCH/probe"` and run `"$SCRATCH/probe"`. Use a fresh temporary job root and fake selfie bytes. Assert that:

- A successful create reloads the same job and selfie bytes.
- A duplicate create throws and leaves the original manifest and selfie intact.
- A staging folder with only `selfie.jpg` is removed on load. A similarly named folder with a non-UUID suffix is untouched. Neither causes a warning.
- A visible UUID folder with no manifest still produces a warning and the previously saved valid job still loads.

**Verify:** The probe exits 0 with all assertions passing. Do not add a test target or commit the probe.

2.2 Build the app and check the diff:

```sh
xcodebuild -project AlterEgo.xcodeproj -scheme AlterEgo -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$SCRATCH/xcode" \
  CODE_SIGNING_ALLOWED=NO -quiet build
git diff --check
```

**Done:** Both commands and the probe exit 0, only the scoped files changed, and the index has the result.

## Stop and report

Stop if `load()` can run concurrently with `create()` in the app, if the staging folder cannot be created under the same root, or if a gate still fails after a correction. Do not auto-delete a legacy UUID folder that lacks a manifest: the app cannot tell an abandoned save from a published job that lost its manifest.

## Maintenance

If another writer or another caller of `load()` is added, revisit the launch-only cleanup assumption. Keep the move as the only step that exposes a new job to recovery.
