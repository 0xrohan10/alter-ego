---
status: not-started
phase: 1
updated: 2026-11-29
---

# Plan 004: Keep finished cards ready when metrics fail

Priority P2. Small effort. Medium fix risk. Correctness. Integrate after 003 because both edit `Pipeline.swift`. Planned at `17e3452`.

## Goal

Let the iPad finish a job after it saves both card files, even if it cannot save timing metrics.

## Context and decisions

`Core/Sources/AlterEgoCore/Pipeline.swift:59-64` ends the card stage with:

```swift
try CardRenderer.render(name: name, title: concept.title, number: number, artwork: avatar, directory: directory)
metrics.renderingSeconds = Date().timeIntervalSince(t3); metrics.totalSeconds = Date().timeIntervalSince(clock)
try encoder.encode(metrics).write(to: directory.appendingPathComponent("metrics.json"), options: .atomic)
return metrics
```

`Core/Sources/AlterEgoCore/CardRenderer.swift:66-67` saves the PDF and JPEG atomically as separate files and returns only after both writes pass. In `App/JobManager.swift:110-115,126-136`, any thrown pipeline error sets `.failed`; a normal return sets `.ready`, queues the initial print, and tries to delete the selfie. On restart, `GuestJob.recover` only promotes jobs from `.generating` (`Core/Sources/AlterEgoCore/Models.swift:33-43`). The CLI promises metrics for comparison runs (`README.md:55-65`), so keep its failure behavior.

## Scope and drift check

Modify only `Core/Sources/AlterEgoCore/Pipeline.swift`, the pipeline call in `App/JobManager.swift`, and the 004 status in `plans/README.md`. Run `git diff 17e3452 -- Core/Sources/AlterEgoCore/Pipeline.swift App/JobManager.swift` first. Checkpoint validation from 003 and the status property from 002 are expected. Stop if rendering, metrics writing or generation completion changed beyond those plans. Keep `CardRenderer`, earlier pipeline stages, API usage writes, CLI code, manifests and print-state rules unchanged. Do not commit or push unless asked.

## Phase 1: Separate the card and timing results [PENDING]

1.1 Add a defaulted `requireCardMetrics: Bool = true` argument to `CharacterPipeline.run`. Leave the `.concept` and `.portrait` paths strict. In the final `.card` path, after the renderer returns, catch only timing encoding or `metrics.json` write errors. If metrics are required, rethrow. Otherwise, log one warning with `Logger` and return the measured timings. Use a fixed message. Do not log job details, paths, guest input or credentials. Keep the renderer outside the diagnostics catch so its errors still propagate.

**Verify:** Run the scratch probe below. A blocked metrics path throws in strict mode and returns successfully in best-effort mode after creating both cards. A blocked card path throws in both modes.

1.2 In `JobManager.pump`, pass `requireCardMetrics: false` to the iPad pipeline call. Leave `generationFinished` unchanged so current manifest persistence, test-card isolation and print-state preservation still apply. The CLI call relies on the strict default.

**Verify:** Run the simulator build and offline CLI demo below. `git diff -- App/JobManager.swift` shows that this plan changes only the pipeline argument.

## Phase 2: Check failure and success paths [PENDING]

2.1 Use a scratch `@main` Swift program outside the checkout. Compile with `swiftc Core/Sources/AlterEgoCore/*.swift "$SCRATCH/Probe.swift" -o "$SCRATCH/probe"` and run `"$SCRATCH/probe"`. Use a fresh directory per case, copy `Fixtures/test-artwork.jpg` as `selfie.jpg`, and call `run` with `demo: true`. Make a nonempty directory named `metrics.json` to block that write. With default arguments, assert that the call throws, but `CardRenderer.isValidCard` returns true for the JPEG and the PDF exists. With `requireCardMetrics: false`, assert that the call returns and both cards exist. In a third case, make a nonempty directory named `card.jpg`. Assert that even `requireCardMetrics: false` throws.

**Verify:** The probe exits 0 with all assertions passing. Do not add a test target or commit the probe.

2.2 Run from the repo root with `SCRATCH` set to a fresh temporary directory:

```sh
xcodebuild -project AlterEgo.xcodeproj -scheme AlterEgo -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$SCRATCH/xcode" \
  CODE_SIGNING_ALLOWED=NO -quiet build
swift run --package-path Core --scratch-path "$SCRATCH/build" alter-ego generate \
  --name Alex --fact 'I collect mechanical watches' --selfie Fixtures/test-artwork.jpg \
  --out "$SCRATCH/demo" --demo
test -s "$SCRATCH/demo/metrics.json"
git diff --check
```

**Done:** All commands and the probe exit 0, the CLI still writes metrics, only scoped files changed, and the index records the result.

## Stop and report

Stop if the design would ignore card or manifest write errors, change the CLI's diagnostics contract, or promote old failed jobs during startup. Report any gate that still fails after a correction.

## Maintenance

The JPEG and PDF are outputs. Timing metrics are optional for the iPad. Keep that distinction if the pipeline gains more file writes.
