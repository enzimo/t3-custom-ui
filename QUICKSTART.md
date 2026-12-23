# Quickstart

## Prerequisites

- [T3 Code](https://t3.codes) on desktop
- git and [Vite+](https://viteplus.dev/guide/) (`vp`)
- Only to re-render the black hole: a Mac, Xcode command line tools, `cwebp`, and `ffmpeg` with libx265 and libvpx-vp9

## Setup

```sh
git clone https://github.com/enzimo/t3-custom-ui.git
cd t3-custom-ui
git config core.hooksPath .githooks   # only if you will commit
./install.sh
```

## Run

In T3 Code, open **View → Use Custom Frontend…**, paste the path the installer printed, and choose **Trust and Use**. Then pick **Abyssal Ocean** in **Settings → Appearance**.

## Verify

- The sidebar starts with **All threads**, and the sliders button next to it opens **Customize**.
- The black hole moves slowly behind the conversation, and stops when you turn off **Animate background**.

## Common edits

| To change | Edit | Then run |
| --- | --- | --- |
| Animation speed | `PLAYBACK_RATE` in `src/captains/backdrop/ThemeBackdrop.tsx` | `./rebuild.sh` |
| Theme colors, thinking text, shade behind messages | `theme/abyssal-ocean.json` | `SYNC_THEME=1 ./rebuild.sh` |
| The black hole's color, tilt or orbit | constants in `tools/blackhole/blackhole.metal` | `tools/blackhole/render.sh` (about 25 minutes on an M1 Max), then `SYNC_THEME=1 ./rebuild.sh` |
| Captain faces | text grids in `src/captains/sprites.ts` | `./rebuild.sh` |

Reload T3 Code after a rebuild.
