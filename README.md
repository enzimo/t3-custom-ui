# t3-custom-ui

A custom look and sidebar for [T3 Code](https://github.com/pingdotgg/t3code): a live black hole behind your conversations, Captains in your sidebar, and T3's own thread list exactly as it ships.

![T3 Code with a golden black hole behind the conversation, and captains with pixel faces in the sidebar](media/captains-layout.webp)

![The black hole turning, at four times its real speed](media/black-hole.webp)

<sub>The black hole at four times its real speed. In the app it moves slowly enough to forget about.</sub>

Built on [Captains](https://github.com/SoulSniper-V2/captains) by [@be_arsh](https://x.com/be_arsh) and maintained by [Enzimo](https://github.com/enzimo).

> **Unofficial.** This is a custom frontend for T3 Code. It isn't affiliated with or endorsed by T3 Tools, Inc.

You don't fork the app. T3 Code has a menu item, **View → Use Custom Frontend…**, that loads your build of the interface into the app you already have. The app and its server keep updating like normal, and one click puts the original interface back.

## What this adds to Captains

- **Abyssal Ocean theme.** Very dark ocean-blue panels in front of a black hole whose gas really orbits: inner strands move faster than outer ones, in a 96-second loop with no visible seam. It comes from a small ray tracer in [`tools/blackhole`](tools/blackhole), not from a stock clip.
- **A switch for the animation.** **Animate background** in the Customize panel swaps the clip for a still. It also stops when the window is hidden, and with your system's Reduce Motion setting.
- **Two sidebar layouts.** **T3 Classic**, the default, keeps T3 Code's own thread list. **Captains** shows the captain tiles and sections. Switch any time from the sliders button next to **All threads**.
- **A way back.** **All threads** sits above Inbox, Active work and Calendar, and each view has a back button.
- **Thinking that stands out.** With Abyssal Ocean, thinking text is brighter than the tool calls around it.
- **Newer web dependencies.** Builds for T3 Code 0.1.17 use releases of `dompurify`, `parse5`, `fast-xml-parser` and `katex` that fix known advisories.

| T3 Classic, the default | The Customize panel |
| --- | --- |
| ![The sidebar with T3 Code's own thread list](media/classic-layout.webp) | ![Choosing the layout, the animation and the views](media/customize-panel.webp) |

## What Captains brings

- **Captains.** Give an agent one job and pin it as a tile. The threads it starts stay under it.
- **Drag to hand off.** Drop any thread on a captain and it joins that captain's crew.
- **18 pixel faces.** They blink, and they light up while they work.
- **Hover for the news.** The last thing a captain said, and what its crew is doing.
- **Sections.** Group threads by hand, with an icon and a color. Running threads collect under Working.
- **Routines and a calendar.** Wake a captain on a schedule and see the week ahead.
- **A Customize panel.** Big tiles, small tiles or a list. Full, compact or one-line threads.

| | |
| --- | --- |
| ![Hovering a captain shows its last message and its threads](media/captains.webp) | ![Making a new captain: face, color, name and job](media/new-captain.webp) |

These two pictures, and the one of Moonlight below, come from the original Captains project.

## Install

You need [T3 Code](https://t3.codes) on desktop, git, and [Vite+](https://viteplus.dev/guide/), the tool T3 Code builds with.

```sh
git clone https://github.com/enzimo/t3-custom-ui.git
cd t3-custom-ui
./install.sh
```

It finds your T3 Code version, downloads the matching source, adds this project's changes and builds them into `~/t3code-captains/dist`. It also adds the Abyssal Ocean and Moonlight themes, unless you already have them. Then, in T3 Code:

1. Open **View → Use Custom Frontend…**
2. Paste the path the script printed.
3. Choose **Trust and Use**.
4. Pick **Abyssal Ocean** in **Settings → Appearance**.

To go back, choose **View → Restore Bundled Frontend**.

**Read the code before you trust it.** A custom frontend runs with your desktop app's permissions: it can read your conversations and run commands. That goes for this one too. Everything it adds is in [`src`](src). It collects nothing and contacts no server of its own.

### Versions

Made for T3 Code 0.1.17. For another version the installer tries the same changes, and if T3 Code has changed the same lines it stops and gives you a prompt to paste into an agent. It has only been run on macOS. On Linux, pass your version: `./install.sh 0.1.17`.

T3 Code updates itself, but this frontend stays at the version you built. To catch up, run `git pull && ./install.sh`.

### Moonlight

The other theme here is Captains' dithered planet, reframed to fit any window size:

![The Captains layout with the Moonlight theme](media/window.webp)

### Only the theme

The themes work without the custom frontend, but then the black hole is a still picture:

```sh
mkdir -p ~/.t3/userdata/themes && cp theme/abyssal-ocean.* ~/.t3/userdata/themes/
```

## Make it yours

After the first install, `./rebuild.sh` copies your edits, runs the tests and rebuilds in about 15 seconds. Reload T3 Code to see them. [QUICKSTART.md](QUICKSTART.md) has the common edits, such as the animation's speed and the look of the black hole.

## Configuration

| Setting | What it does |
| --- | --- |
| **Customize** panel in the sidebar | Layout, sizes, sorting, visible views, **Animate background** |
| `CAPTAINS_DIR` | Where T3 Code's source is built. Default `~/t3code-captains` |
| `T3_THEMES_DIR` | Where `install.sh` puts themes. Default `~/.t3/userdata/themes` |
| `SYNC_THEME=1` | Makes `rebuild.sh` install the theme files too, replacing the installed copies |

## Testing

- `./rebuild.sh` runs the unit tests for the sidebar logic, stored options, theme files and clip loading before it builds.
- `python3 -m unittest discover -s tests` tests the repository's own scripts.
- `python3 scripts/check_personal_details.py` checks files and commits for personal details. GitHub runs it on every push.

How a change looks still has to be checked in T3 Code.

## More

- [docs/architecture.md](docs/architecture.md): how the pieces fit together, and why
- [ui/DESIGN.md](ui/DESIGN.md): colors, motion and other visual rules
- [GOTCHAS.md](GOTCHAS.md): lessons that cost time once already
- [TODO.md](TODO.md): known gaps
- [AGENTS.md](AGENTS.md) and [CONTRIBUTING.md](CONTRIBUTING.md): rules for agents and people who change this

## Thanks

To [@be_arsh](https://x.com/be_arsh) for [Captains](https://github.com/SoulSniper-V2/captains). To [Julius Marminge](https://github.com/juliusmarminge), who built [custom frontends](https://github.com/pingdotgg/t3code/pull/51214), and to Theo and everyone at T3 Tools for keeping T3 Code open source.

MIT, see [LICENSE](LICENSE). Captains is © 2026 SoulSniper-V2 and T3 Code's source is © 2026 T3 Tools Inc. The license covers the code, not the T3 Code name or logo.
