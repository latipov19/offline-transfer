# UI Validation

The interface follows iOS-style "liquid glass": a static aurora backdrop,
translucent rim-lit surfaces with continuous (superellipse) corners, large
titles, capsule buttons, Cupertino icons and page transitions with swipe-back.

## Performance rules

- The aurora is painted once into its own layer; idle screens schedule no frames.
- Cards are drawn as translucent fills with a gradient rim instead of backdrop
  blurs; over a smooth backdrop the result is the same at a fraction of the cost.
- A real `BackdropFilter` is used only where content scrolls beneath (the top bar,
  enabled only after scrolling) and in transient dialogs and toasts.
- Animations run only on interaction or state change (press scale, segmented
  thumb, progress easing, waiting pulse) and respect "remove animations".
- Transfer progress reaches the UI at most every 200 ms; history writes are
  throttled to status changes and one write per 2 s.

## Languages

Uzbek (Latin), Russian and English via `gen-l10n` (`lib/l10n/*.arb`). Units,
decimal separators, durations, dates and Russian plural forms follow the
language; transfer errors travel between phones as codes, so each side reads
them in its own language. The foreground-service notification uses the app
language even when it differs from the phone's.

## Intro

Two particles (the two phones) spiral into the logo, a flash and shock rings
mark the connection, a specular sweep crosses the icon, the name tracks in, then
the logo flies into the home header (Hero). About 2 s; tap to skip; skipped when
the system disables animations.

## Automated checks (`flutter test test/ui_design_test.dart`)

- Nine screen states at 320x568, 390x844, 800x600 and 568x320, at text scales
  1.0 and 2.0, in all three languages, scrolled to the end without layout
  exceptions.
- Intro: plays and lands on home with the logo hero, tap skips, reduced motion
  skips it entirely.
- Language switching applies immediately and is remembered.
- Idle home: no scheduled frames and no backdrop filters.
- Top bar gains its blur only after content scrolls underneath.
- Loading/disabled buttons, pause/cancel callbacks, pause disabled while waiting.
- Device-name editing and immediate theme switching.
- History with every status and long names on a small screen at 2x text.
- PNG previews for both themes in `build/ui-preview/`.
