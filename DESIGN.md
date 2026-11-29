# Guest interface

The guest's input is the focal point. The app name is not a hero, headline or logo treatment.

- Center the first-name field and its next button. Keep them together above the keyboard.
- Use system type, opaque writing surfaces and readable ink. Keep the background out of the input area.
- Keep the requested starry night. Only the stars move. They drift and twinkle slowly, stop under sheets and camera capture, and stop when the app is inactive.
- The sky does not follow Reduce Motion. Do not add a motion switch.
- Keep one primary action per step. The next arrow performs an action, has a 52-point touch target and is labeled "Next" for VoiceOver.
- Do not add slogans, app-name branding, dashboard layouts, card stacks, glass panels, glowing controls or decorative arrows.
- Keep the disclosure once. Show other instructions only when an error requires action.
- Preserve immediate guest reset, test-mode isolation and the camera's 3:4 framing.

These are task-specific decisions, not a ban on blue buttons, rounded inputs or warm-white backgrounds.

## References

Five independent sources informed the review on 29 November 2026:

- [Nielsen Norman Group, AI prototyping](https://www.nngroup.com/articles/ai-prototyping/). Check task fit, grouping, contrast and working states. A familiar website template can still be wrong for the task.
- [Anthropic, frontend-design skill](https://github.com/anthropics/skills/blob/main/skills/frontend-design/SKILL.md). Avoid repeated generated-layout defaults and interchangeable copy. Treat this as design guidance, not usability research.
- [Paul Bakaus, Slop](https://impeccable.style/slop/). Check for nested cards, redundant explanations, glass/glow decoration and competing motion. This is an opinionated design catalog.
- [Apple, Motion](https://developer.apple.com/design/human-interface-guidelines/motion) and [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility). The review covered native control sizes, keyboard behavior, VoiceOver, Dynamic Type and motion. The requested sky animation does not follow Reduce Motion.
- [W3C, Pause, Stop, Hide](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide.html). Continuous movement can distract. This web standard was a reference, not a requirement for extra controls in this single-device native app.

A screenshot review cannot prove that capture, generation, printing or recovery works. Keep those device checks in [VALIDATION.md](VALIDATION.md).

The opaque input colors have calculated contrast of 16.1:1. The enabled white-on-blue action has 6.3:1. Portrait and landscape keyboard tests verify that the next button remains above the keyboard.
