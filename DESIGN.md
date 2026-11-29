# Guest interface

Show the guest's input, not the app name.

- Center the first-name field and its next button. Keep them together above the keyboard.
- Use system fonts and light text directly on the sky. Mark input fields with an underline, not a white panel.
- Scatter the stars with a seeded random generator. Keep their positions fixed and let each twinkle at its own pace. Add faint blue-violet nebula clouds.
- Show a shooting star about once a minute, with irregular gaps of 30 to 90 seconds. Update the sky about 30 times per second. Pause updates when Settings or the camera opens, or when the app is inactive.
- The sky does not follow Reduce Motion. Do not add a motion switch.
- Keep one primary action per step. The next arrow performs an action, has a 52-point touch target and is labeled "Next" for VoiceOver.
- Do not add slogans, app-name branding, dashboard layouts, card stacks, glass panels, glowing controls or decorative arrows.
- Show error instructions when needed. Do not add explanatory copy below the form.
- Reset the form after submission. Never print test cards. Keep the camera's 3:4 frame.
- Show confirmation for three seconds, with a "Next guest" button to dismiss it sooner. Fade the confirmation and captured selfie in over 160 milliseconds. Pulse the recording indicator while the microphone is recording.

## References

The review used five sources on 29 November 2026:

- [Nielsen Norman Group, AI prototyping](https://www.nngroup.com/articles/ai-prototyping/). Check whether the design fits the task and handles input, errors and loading.
- [Anthropic, frontend-design skill](https://github.com/anthropics/skills/blob/main/skills/frontend-design/SKILL.md). Avoid generic layouts and copy. This is design advice, not usability research.
- [Paul Bakaus, Slop](https://impeccable.style/slop/). Avoid nested cards, repeated explanations, glass effects and competing animations. These are the author's design opinions.
- [Apple, Motion](https://developer.apple.com/design/human-interface-guidelines/motion) and [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility). Guidance on controls, keyboards and motion.
- [W3C, Pause, Stop, Hide](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide.html). Guidance on distracting movement. This app keeps the requested star animation without another setting.

A screenshot cannot verify capture, generation, printing or recovery. Check those on the iPad. See [VALIDATION.md](VALIDATION.md).

Before their removal, keyboard tests confirmed that the next button stayed above the keyboard in portrait and landscape.
