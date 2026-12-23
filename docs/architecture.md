# Architecture

## Two folders

- **This repository** holds everything that is ours: source, patches, themes and tools.
- **The build checkout**, `~/t3code-captains` by default, is T3 Code's own source at the release tag that matches the installed app. `install.sh` creates it and `rebuild.sh` updates it. T3 Code loads the result, `dist/`, through **View → Use Custom Frontend…**. The desktop app and its server are never rebuilt.

This keeps T3 Code's source out of the repository, so supporting a new version means refreshing one patch rather than merging a fork.

## Parts

| Path | What it is |
| --- | --- |
| `src/captains/` | All added UI. Copied to `apps/web/src/components/captains` |
| `src/captains/captains.logic.ts` | Sidebar layouts, views, sections and order, as plain functions |
| `src/captains/sidebarOptions.ts` | Options kept in the browser's local storage. New fields need a decoding default, so older saved options still load |
| `src/captains/backdrop/` | Plays a theme's looping clip behind the conversation |
| `src/patches/<version>.patch` | Hooks the UI into T3 Code: `Sidebar.tsx`, `SidebarThreadRow.tsx`, `ChatView.tsx`, `NoProjectsHero.tsx` |
| `src/patches/<version>-dependencies.patch` | Newer releases of web dependencies with known advisories |
| `theme/` | Theme files T3 Code reads from `~/.t3/userdata/themes` |
| `tools/blackhole/` | Renders the Abyssal Ocean clip and still |

## Sidebar layouts

**T3 Classic** is the default and leaves every thread in T3 Code's native list. `partitionSidebarForLayout` returns nothing to hold back in that layout, so no thread can go missing from it. **Captains** moves captains, their crews and sections into their own lists.

## Animated background

From back to front, inside each conversation area:

1. The theme's still, painted by the theme's CSS (`::before`, `z-index: -2`). It is the clip's first frame.
2. The clip, a `<video>` from `ThemeBackdrop.tsx` (`z-index: -2`, later in the tree).
3. The theme's shade (`::after`, `z-index: -1`), which keeps text readable.

The still shows alone in the stock frontend, while the clip loads, if it cannot play, when **Animate background** is off, and under Reduce Motion. `themeClips.ts` maps a theme id to its clip, so another theme can have one too.

The clip is 1440 frames of 2560×1440, 10-bit VP9. Ten bits avoid banding in the dark sky, and VP9 is decoded in hardware on Apple silicon and in software elsewhere. It is encoded as 48 seconds at 30 frames a second and played at half speed: 15 frames a second for 96 seconds. Fewer frames a second cost less compute, and at this pace the steps are too small to see. To make it slower still, raise `seconds` in `render.sh` rather than lowering `PLAYBACK_RATE`, which would drop frames.

## Black hole renderer

`blackhole.metal` traces light around a non-rotating black hole through a thin volume of gas. The gas turns faster near the center, so any pattern in it winds up and would never return to its start. Two generations of gas, half a loop apart, therefore fade in and out: each is invisible when it resets, which makes the loop seamless. The squares of their weights add up to one, so contrast stays even.

## Regenerating the patch

After editing one of the four patched files in the build checkout. `BASE` is the T3 Code release commit, the parent of the "Captains sidebar" commit that `install.sh` makes:

```sh
git -C ~/t3code-captains diff BASE -- \
  apps/web/src/components/ChatView.tsx apps/web/src/components/NoProjectsHero.tsx \
  apps/web/src/components/Sidebar.tsx apps/web/src/components/sidebar/SidebarThreadRow.tsx \
  > src/patches/0.1.17.patch
```
