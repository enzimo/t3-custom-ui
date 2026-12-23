# GOTCHAS

Repo-specific lessons that should influence future work. Routine TODOs and feature ideas do not belong here.

Entry format: date, area, what was observed, root cause, fix, and a guardrail.

## 2026-12-22: Blurs over a video cost far more than the video

- Area: `theme/abyssal-ocean.json`
- Observed: the animated background used a lot of compute, although the clip was decoded in hardware.
- Root cause: message cards and the composer had `backdrop-filter: blur()`. The browser redoes each blur for every video frame. On a test page, Chrome used about 28% CPU with the blurs at 30 frames a second and about 6% without them.
- Fix: no `backdrop-filter` on anything over the clip. The cards are slightly more opaque instead.
- Guardrail: a unit test fails if the theme uses `backdrop-filter`.

## 2026-12-22: The desktop app cannot stream a looping video

- Area: `src/captains/backdrop/themeClips.ts`
- Observed: from reading its source, T3 Code's `t3code://` protocol answers every request with the whole file and ignores Range requests, which a `<video>` needs to seek back to its start.
- Fix: the clip is downloaded once as a blob, which can always be seeked.
- Guardrail: a unit test covers the download, its reuse, and a retry after a failure.

## 2026-12-22: Switching the sidebar layout crashed the app

- Area: `Sidebar.tsx` in `src/patches/0.1.17.patch`
- Observed: `Cannot read properties of undefined (reading 'length')` when switching from T3 Classic to Captains.
- Root cause: `!captainsLayout && useClientSettings(...)` skipped a React hook in one layout, so the number of hooks changed.
- Fix: call the hook first, then combine the values.
- Guardrail: a unit test looks for this pattern. T3 Code's own lint cannot run in the build checkout, because only the web app's packages are installed. It stops with an error instead of reporting problems, so read its output before calling it clean.
