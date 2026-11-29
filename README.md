# Alter Ego

An iPad check-in app for the Southwind Labs Christmas party in December 2026. Each guest enters their first name, speaks a fact and takes a selfie. The app generates a fictional character and prints a colour card on a Canon SELPHY CP1500. Guests collect their cards away from the iPad.

The app runs on the iPad without a backend. It uses SwiftUI, AVFoundation, on-device speech recognition, OpenAI and AirPrint. The app and Mac CLI use the same local Swift package.

The app is not yet ready for the event. See [VALIDATION.md](VALIDATION.md) for completed checks and the remaining device tests.

Guests enter their details over an animated night sky. The screen has no app title or marketing text. The stars ignore Reduce Motion. [DESIGN.md](DESIGN.md) records the design choices and sources.

After submission, the app resets the form and shows a confirmation for three seconds. "Next guest" dismisses it sooner. Generation and printing continue in the background.

## Install from the Mac

Open `AlterEgo.xcodeproj` in Xcode 16 or newer. In Signing & Capabilities, select your development team. Connect the iPad, trust the Mac and enable Developer Mode. Select the iPad as the run destination, then build and run.

This is a direct Xcode install. No App Store release or TestFlight setup is needed. The app requires iPadOS 17 or newer. Check that the signing profile remains valid through the party.

On the iPad:

1. Open Settings using the gear icon. Paste an event-specific OpenAI API key and save it. The app stores it in Keychain. You can copy it from the Mac with Universal Clipboard.
2. Choose the AirPrint printer and print a calibration card. Check its size, crop and colour.
3. Try a full check-in. Grant camera, microphone and speech permissions when asked.

Keep the iPad plugged into power and the app open during the event. The app prevents auto-lock while open. iPadOS can suspend generation and printing if the app is in the background.

The iPad and printer must be on a Wi-Fi network without client isolation. The printer needs a compatible 2.4 GHz network. The iPad needs internet access for OpenAI.

## Test without printing

Turn on **Test mode** in Settings, then check in as usual. After submission, Settings opens and shows the job's progress. When it finishes, tap **View card**.

Each test makes real API requests and costs money. Test cards never enter the print queue, even after you turn test mode off or restart the app. Other cards wait while test mode is on. Turn it off before guests arrive.

The camera uses a fixed 1× zoom and a centered portrait frame with a 3:4 ratio. Apple's rotation coordinator sets the preview and capture angles. Both use a mirrored selfie view. The app applies EXIF orientation before cropping and saving the photo. Check the preview against the saved selfie in portrait and both landscape directions on the event iPad.

## Run the CLI on a Mac

The CLI requires macOS 13 or newer and Xcode's Swift toolchain.

```sh
cd Core
swift run alter-ego generate \
  --name Alex \
  --fact 'I collect mechanical watches' \
  --selfie ../Fixtures/test-artwork.jpg \
  --out ../output/demo \
  --demo
```

`--demo` uses the supplied illustration and a fixed concept. It makes no API calls. It tests rendering, not facial likeness or AI output quality.

For live generation, set `OPENAI_API_KEY` through your password manager or secure shell environment. Use a consenting person's JPEG selfie. Do not paste keys into source files or commands that your shell saves to history.

Use `concept` instead of `generate` to stop after text inference. It does not require `--selfie`. Use `portrait` to stop after artwork generation. Continue with the same inputs and output directory using `--resume`. Keep `--demo` if you started in demo mode.

Supported overrides are `--text-model`, `--image-model`, `--quality`, `--prompt-file` and `--number`. Use a new output directory when comparing models, prompts or guest inputs. Resume reuses saved results. `run-mode.json` prevents mixing demo and live results.

To change the card layout or title without another API request:

```sh
swift run alter-ego render --name Alex --out ../output/demo --title 'Keeper of Borrowed Tuesdays'
```

The CLI saves the input selfie, concept, image prompt, artwork, JPEG card, PDF and timing metrics in the output directory. Live requests also save `concept-usage.json` and `image-usage.json`. These record token usage for each saved stage, not a complete billing history. Delete private test files after use. Keep them out of Git.

## Models and artwork

The default text model is `gpt-6-luna` with `service_tier: "fast"` and `reasoning.effort: "none"`. Fast processing is a request setting, not a separate model ID. The default image model is `gpt-image-2.6-flare`, with medium quality and complexity.

The prompts ask for one visual joke that keeps the guest's role and face recognizable. They request a traditional oil portrait with warm light, a dark background and visible brushwork. Christmas decoration is optional and limited to one small detail.

The text model supplies a short character title, not an image description. Core Graphics typesets the guest's name and that title on the card. The image model paints the artwork without text.

Prompt changes affect new generations. Retrying a job reuses its saved concept and artwork. It does not redraw an existing image.

Cards are portrait, 100 × 148 mm, with a 1200 × 1776 pixel sRGB JPEG. The PDF has the same physical dimensions. Check readability and crop with the actual paper and lanyard holder.

## Jobs and recovery

The app runs up to three generation jobs at once and submits print jobs one at a time. A slow generation does not block a finished card from printing. Each job has separate generation and print states.

The app saves each new job's manifest and selfie before it adds the job to the queue. It keeps job files under Application Support/AlterEgoJobs and uses them after a restart.

- An interrupted generation needs a manual retry. Saved stages do not make another API request.
- If a saved stage is damaged, check whether the card already printed before starting a new check-in.
- A valid completed card can recover without another generation.
- An interrupted or failed print needs manual review. Check the printer before reprinting.
- Successful AirPrint completion means the app sent the job. Only a person checking the physical card can mark it as printed.
- A missing or damaged card can be restored without changing its previous print status.
- Reprinting does not call OpenAI.

UIKit displays a system print progress indicator. Test whether it interferes with successive check-ins on the actual iPad.
When printing needs attention, a message appears beside the Settings gear. Guests can still check in.

There is no total generation limit. A damaged manifest or storage error stops new work so the app does not repeat uncertain operations.

## USB printing fallback

The CP1500 does not support direct USB printing from the iPad. Keep a MacBook and USB data cable available.

Pause printing in Settings and wait for the current print request to finish. Export the cards to the Mac. Check which cards already printed before sending any over USB. Select postcard media on the Mac, then mark each collected card as printed in the app before resuming AirPrint.

Exported filenames include the card number and print state. Do not print an entire export without checking it.

## Privacy

The app sends selfies and fact text to OpenAI. Speech recognition runs on the iPad, and the app does not save audio. The app deletes the raw selfie after it saves a completed card. Failed jobs keep the selfie and saved stages for retry. Test jobs follow the same deletion rules.

The app keeps fact text, generated artwork and cards until you delete its data. Job files are excluded from device backup where possible. OpenAI's retention rules are separate from local deletion.

Use an event-specific API key and revoke it after the party. Remove it from Settings before deleting the app. Delete the app, rather than offloading it, to remove job data. Delete any private exports from the Mac too. Never commit API keys, guest data, private photos or generated guest cards.

## Before the party

Complete the [device checks](VALIDATION.md#remaining-device-checks). Bring RP-108 supplies, lanyards, the iPad charger and stand, printer power, a MacBook and a USB cable.

## References

- [OpenAI models](https://developers.openai.com/api/docs/models)
- [GPT Image 2.6 Flare](https://developers.openai.com/api/docs/models/gpt-image-2.6-flare)
- [Image editing](https://developers.openai.com/api/docs/guides/image-generation)
- [Structured outputs](https://developers.openai.com/api/docs/guides/structured-outputs)
- [Apple on-device speech](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest/requiresondevicerecognition)
- [Apple printing](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller)
