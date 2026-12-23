# UI Design System

This is the project design guidance file for agents and contributors. It covers
what this project adds: the Abyssal Ocean theme, the animated background and the
sidebar. Everything else follows T3 Code's own design.

## Agent Workflow for UI Work

Before creating or changing UI elements, agents must:

- Read this file and use it as the source of truth for visual design choices.
- Tell the user that `ui/DESIGN.md` is the project's design reference before
  starting UI implementation.
- If this file still contains placeholder guidance, ask whether the user wants
  to define or update the design direction before implementation.
- When the user gives durable design direction, update this file in the same
  change so future UI work stays consistent.
- If a requested UI change conflicts with this file, call out the conflict and
  confirm whether `ui/DESIGN.md` should be updated.

## Purpose

`DESIGN.md` captures the visual rules that humans and AI coding agents should
apply when building this project's UI. It should eventually document colors,
typography, spacing, component patterns, elevation, motion, responsive behavior,
and practical do's and don'ts in plain Markdown.

## Visual Theme and Atmosphere

Calm, very dark and spacious. Abyssal Ocean puts near-black ocean-blue panels in
front of a golden black hole. The background sets a mood; text always wins over it.

- Gold belongs to the black hole, blue to the interface. Do not use gold for controls.
- Gold in the picture has to survive the shade over it. Judge its color through the shade.
- The sidebar should feel like T3 Code, not like a separate app.

## Color Palette and Roles

`theme/abyssal-ocean.json` is the source of truth. The main roles:

| Role | Value |
|---|---|
| Canvas | `#050a11` |
| Sidebar | `#050a12` |
| Surface, raised, overlay | `#060c15`, `#0a1422`, `#0e1a2b` |
| Accent and focus | `#6bb7ee` |
| Message action | `#5ad0dc` |
| Text, muted text | `#e8f1fa`, `#89a0b8` |
| Thinking text | `#c3dcf2`, brighter than the tool calls around it |
| Assistant message card | `rgba(5,11,20,.84)` |
| Your message bubble | `rgba(13,27,46,.93)` |

Use T3 Code's color roles before writing CSS.

## Typography

T3 Code's own fonts, sizes and weights. Do not add any.

## Layout and Spacing

T3 Code's own spacing. Text in the conversation sits on a card or on the theme's shade, never directly on the picture.

## Components

Reuse T3 Code's components (`Popover`, `Switch`, `ToggleGroup`, `Button`).

- Sidebar options live in the **Customize** panel, and apply as they are changed.
- Hide an option that does nothing at the moment. **Animate background** only shows for a theme that has a clip.
- Label a switch with what it does when on, such as "Animate background".

## Depth, Borders, and Shape

- Message cards: 12px radius and a 1px blue border at low opacity.
- Separate layers with opacity, not blur. `backdrop-filter` over the animated background is not allowed (see `GOTCHAS.md`).

## Motion

- The background moves slowly: a 96-second loop at 15 frames a second. It must loop without a visible seam or pulse.
- Everything that moves on its own can be turned off, stops with Reduce Motion, and stops when the window is hidden.
- A still that replaces a clip is the clip's first frame.

## Time And Expiration Displays

- User-facing websites should not expose raw ISO timestamps as the primary
  visible time format. Keep raw timestamps in data attributes, logs, APIs, or
  diagnostic details only.
- Absolute times shown to users should be local and readable, with a timezone
  label when ambiguity matters.
- Short-lived sessions, credential forms, broker auth pages, and setup tokens
  should show remaining lifetime as a countdown, not as a full date.
- Countdown timers must be functional when displayed:
  - compute from a real machine-readable expiration value,
  - update at least once per second for minute/second displays,
  - switch to a clear `expired` state when time has elapsed,
  - keep working in generated previews and standalone broker pages.
- For short expirations, prefer `m:ss` such as `14:59`; this is more scannable
  than prose such as `about 15 minutes`.
- Countdown styling should use normal readable text weight and color. Do not
  communicate urgency through color alone.
- Tests or preview checks should verify both the initial readable value and
  that the countdown changes over time when countdown behavior is added or
  modified.

## Responsive Behavior

The background covers its area and stays centered, so narrow panes crop its sides and keep the black hole.

## Do's and Don'ts

- Do keep the shade over the background when changing the picture.
- Do check text over the brightest part of the picture.
- Do update this file when a durable design choice changes.
- Do not add artwork with unclear origin. Pictures are rendered by code in this repository or credited.

## Agent Prompt Guide

When asked to build or modify UI, use this prompt stance:

> Read `ui/DESIGN.md` first. If it contains placeholders for the relevant
> design area, bring that to the user's attention before implementing visual UI
> choices. Apply documented tokens and component rules exactly. Update
> `ui/DESIGN.md` when the user makes durable design decisions.

## Source Notes

This starter follows the general DESIGN.md convention: a Markdown design-system
reference that captures colors, typography, spacing, components, elevation,
guidelines, responsive behavior, and agent-facing instructions so AI coding
agents can build consistent UI.
