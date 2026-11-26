# Validation — 25–26 November 2026

**Not ready for event acceptance.** The software checks below pass. Live inference and physical hardware checks remain open.

## Executed

Environment: Xcode 27.2 (27B52), Swift 6.4.2, macOS. No third-party package dependencies.

| Check | Result |
| --- | --- |
| `cd Core` then `swift test` | 18 passed. Includes recovery, corrupt manifests/cards, print-state preservation, bounded queue policy, request schemas, mock HTTP transport, API error redaction and rendering. |
| Signed simulator `xcodebuild test` | Three passed on iPad Pro 11-inch (M5), iPadOS 26.5 simulator. Welcome/settings, Keychain save/remove with a fake key, typed fact navigation and printer-picker presentation/cancellation. No guest submitted or live API called. |
| Release `iphoneos` build with `CODE_SIGNING_ALLOWED=NO` | Passed. This is compilation, not an installable signed release. |
| Release device signing | Blocked: target requires a development team. No team or provisioning settings were changed. |
| CLI `concept`, `portrait`, `generate --resume`, `render --title` | Executed offline with the repository illustration. JPEG inspected visually. Automated test verifies 1200 × 1776 pixels, approximately 304.8 dpi and one PDF page of 100 × 148 mm. |
| Visual critique | Astra reviewed the source and an offline card render. Kiosk screenshot inspected on the simulator. No likeness or physical print quality claim. |

Run simulator tests from the repository root:

```sh
xcodebuild -project AlterEgo.xcodeproj -scheme AlterEgo \
  -destination 'platform=iOS Simulator,name=iPad Pro 11-inch (M5)' \
  -parallel-testing-enabled NO test
```

Use a dedicated simulator with no event key or printer selected. The credential test skips if a key already exists and never replaces a stored event key. Do not disable simulator signing: unsigned builds returned Keychain error `-34018`; normal local simulator signing resolved it.

## Official API contract check

Checked the current official references, not only the existing source:

- [Luna](https://developers.openai.com/api/docs/models/gpt-6-luna): `gpt-6-luna`, Responses support, structured outputs and `reasoning.effort: "none"`.
- [Responses create](https://developers.openai.com/api/reference/resources/responses/methods/create): `service_tier: "fast"`, `store: false`, `text.format` with strict `json_schema`, required properties and `additionalProperties: false`.
- [Flare](https://developers.openai.com/api/docs/models/gpt-image-2.6-flare) and [image edits](https://developers.openai.com/api/reference/resources/images/methods/edit): `gpt-image-2.6-flare`, multipart `image[]`, prompt, `1024x1536`, medium quality/complexity, JPEG output, `n=1`, base64 image response and token usage. No unsupported `input_fidelity` or `response_format` is sent.
- Apple's [direct printing](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller/print(to:completionhandler:)) starts a print operation and displays a progress indicator. Its [completion handler](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller/completionhandler) reports successful print-job completion, not independent physical collection. The app conservatively records `.submitted`; only operator reconciliation records `.printed`.

Documentation confirms the request contract, not account access or runtime model behavior. A live event-project key and consenting selfie are still required to verify entitlement, rate limits, latency, usage and artistic quality.

## Remaining physical acceptance gates

- [ ] Select a development team, sign and install on the event iPad. Confirm provisioning lasts through the party.
- [ ] Capture/retake front-camera selfies in portrait and landscape. Check orientation, mirroring, permissions and background/foreground recovery.
- [ ] Test on-device speech in a noisy room, denied permissions and typed fallback. Verify no audio file is retained.
- [ ] Run 5–10 consenting selfies through Luna Fast and Flare. Compare likeness, humor, consistency and latency; inspect usage records. Keep all artifacts out of Git.
- [ ] Print calibration and a real card on RP-108. Verify 100 × 148 mm, crop, colour, name/title readability and fit in the actual holder.
- [ ] Submit at least eight guests rapidly, then rehearse approximately 60 jobs. Verify at most three generations, serial print submission, immediate intake reset and system print UI behavior.
- [ ] Refill the 18-sheet cassette, interrupt Wi-Fi/internet, and force-quit during generation/printing. Verify retry from saved artifacts and manual review without duplicate prints.
- [ ] Pause, export, print over USB from the Mac, reconcile physically printed cards and resume. Test the venue LAN without client isolation. Prepare supplies and delete event data/revoke the key after use.

Queue-policy and recovery unit tests do not replace a sustained native scheduler, printer or crash-recovery rehearsal.
