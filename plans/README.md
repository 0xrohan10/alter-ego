# Alter Ego implementation plans

All five findings in the [party readiness audit](alter-ego-audit.html) have a plan. The plans use revision `17e3452`, reviewed on 29 November 2026.

| Plan | Change | Priority | Effort | Depends on | Status |
| --- | --- | --- | --- | --- | --- |
| [001](001-publish-complete-jobs.md) | Publish only complete jobs | P1 | Medium | None | DONE |
| [002](002-show-print-hold.md) | Show the host when printing needs attention | P1 | Small | None | DONE. Printer rehearsal pending. |
| [003](003-validate-checkpoints.md) | Validate saved generation files | P1 | Medium | None | DONE |
| [004](004-decouple-card-metrics.md) | Keep finished cards ready when metrics fail | P2 | Small | Integrate after 003 | DONE |
| [005](005-clean-cancelled-selfies.md) | Retry selfie cleanup for cancelled jobs | P2 | Small | Integrate after 001 | DONE |

The simulator build, offline CLI demo and failure probes passed. A simulator launch showed the print warning after recovering an interrupted print. It also removed abandoned staging and the cancelled job's selfie. The post-resume warning, landscape layout, live generation and AirPrint still need the event rehearsal. See [Remaining device checks](../VALIDATION.md#remaining-device-checks).

The optional queue totals and PDF export comparison are separate from the five findings. The audit deferred changing the double JPEG encode until the event iPad shows a visible delay. It set aside adding automated test targets, CI or a new queue design for this one-time event.

Status values: TODO, IN PROGRESS, DONE, BLOCKED or REJECTED. Add a short reason for BLOCKED or REJECTED.
