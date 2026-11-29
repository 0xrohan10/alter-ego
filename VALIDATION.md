# Validation

Updated 29 November 2026.

The app is not yet ready for the event. The software checks below pass. Camera framing on the physical iPad, live image quality and printing still need testing.

## Completed checks

Environment used Xcode 27.2, Swift 6.4.2 and macOS.

| Check | Result |
| --- | --- |
| `cd Core` then `swift test` | 25 tests passed. They cover job recovery, corrupt files, print-state preservation, test-card isolation, request schemas, mock HTTP requests, key redaction and rendering. |
| Selfie orientation | The tests pass for all eight EXIF orientations, including mirrored images. The output has upright pixels and an exact 3:4 crop. This does not test the camera sensor or live preview. |
| Signed simulator `xcodebuild test` | Five tests passed on an iPad Pro 13-inch simulator running iPadOS 26.5. They cover Settings, Keychain save and removal with a fake key, typed fact input, the printer picker, test-mode persistence and keeping the next action above the keyboard in portrait and landscape. |
| Signed Release build for iPad | Passed for the connected iPad Air 11-inch. Signing uses a local command-line team setting. The public project does not contain a personal team ID. |
| Direct installation | The updated signed build installed and launched on the physical iPad on 29 November. This did not test camera capture, speech or live generation. |
| Signing expiry | The current provisioning profile expires on 6 December 2026 at 05:10:37 UTC. Rebuild and reinstall close enough to the party that the profile remains valid that night. |
| CLI rendering | The offline CLI generated the updated card, and its layout was inspected. Tests verify 1200 × 1776 pixels, about 304.8 dpi and one PDF page of 100 × 148 mm. The CLI stage and re-render commands were also exercised on 25 November. |
| Visual review | Astra reviewed the earlier source and offline card. The current copy removes expedition and crew labels. Live image quality with the revised prompts has not been evaluated. |

The guest-first night-sky redesign also received Astra's screenshot review. The review found no portrait layout blockers. The landscape UI test verifies actual window rotation and checks the next button against the keyboard frame. An older 11-inch simulator did not rotate during the test; the fresh 13-inch simulator did.

Input text has a calculated contrast ratio of 16.1:1 against the opaque writing surface. The enabled action has white text or an icon at 6.3:1 against its blue background. These calculations do not replace on-device checks of Dynamic Type, VoiceOver and motion.

Run simulator tests from the repository root:

```sh
xcodebuild -project AlterEgo.xcodeproj -scheme AlterEgo \
  -destination 'platform=iOS Simulator,name=iPad Pro 11-inch (M5)' \
  -parallel-testing-enabled NO test
```

Use a dedicated simulator with no event key or printer selected. The credential test skips if a key already exists. It never replaces a stored event key. Keep simulator signing enabled. Unsigned builds returned Keychain error `-34018`.

## API checks

The official documentation confirmed the request fields on 25 November:

- [Luna](https://developers.openai.com/api/docs/models/gpt-6-luna) supports `gpt-6-luna`, the Responses API, structured outputs and `reasoning.effort: "none"`.
- [Responses create](https://developers.openai.com/api/reference/resources/responses/methods/create) supports `service_tier: "fast"`, `store: false` and a strict JSON schema in `text.format`.
- [Flare](https://developers.openai.com/api/docs/models/gpt-image-2.6-flare) and [image edits](https://developers.openai.com/api/reference/resources/images/methods/edit) support `gpt-image-2.6-flare`, multipart `image[]`, `1024x1536`, medium quality and complexity, JPEG output and `n=1`. The app reads the base64 image and records usage. It does not send `input_fidelity` or `response_format`.

Mock HTTP tests check requests and responses without contacting OpenAI. These tests do not prove account access, model behavior or image quality.

## Camera and printing checks

Apple's [rotation coordinator](https://developer.apple.com/documentation/avfoundation/avcapturedevice/rotationcoordinator) supplies separate preview and capture angles. The app uses those angles, fixed 1× zoom and a centered 3:4 frame. Preview and capture use mirroring. ImageIO applies EXIF orientation before the app saves the selfie.

Apple's [direct-print API](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller/print(to:completionhandler:)) displays a progress indicator. Its [completion handler](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller/completionhandler) reports print-job completion. It does not independently verify that a physical card came out. The app records `.submitted` until an operator marks it `.printed`.

## Remaining device checks

- [ ] Reinstall near the party and confirm that signing remains valid through the event.
- [ ] Compare the camera preview and saved selfie in portrait, upside-down portrait and both landscape directions. Rotate immediately before taking a photo. Check the crop, mirror direction, zoom and behavior after locking and unlocking the iPad.
- [ ] Test on-device speech in a noisy room, denied permissions and typed input. Confirm that the app does not save audio.
- [ ] Generate cards from five to ten consenting selfies with the revised prompts. Check likeness, humor, consistency, latency and usage. Keep all guest files out of Git.
- [ ] Generate a test card, close and reopen the app, turn test mode off and resume printing. Confirm that the test card stays out of the print queue.
- [ ] Print calibration and real cards on RP-108. Check physical dimensions, colour, crop, text size and lanyard fit.
- [ ] Submit at least eight guests quickly, then rehearse about 60 jobs. Check the three-generation limit, serial printing, immediate guest reset and system print UI.
- [ ] Refill paper, disconnect Wi-Fi and force-quit during generation and printing. Check recovery and manual review. Exercise USB export, physical reconciliation and return to AirPrint.

Unit tests do not replace the device rehearsal. Prepare the venue network and supplies, then revoke the API key and delete private files after the party.
