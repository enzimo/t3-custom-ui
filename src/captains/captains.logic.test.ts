import type { EnvironmentThreadShell } from "@t3tools/client-runtime/state/models";
import { EnvironmentId, type ScheduledTask, ThreadGroup, ThreadId } from "@t3tools/contracts";
import { themeCssLoadsRemoteFiles } from "@t3tools/shared/themeCss";
import * as Schema from "effect/Schema";
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vite-plus/test";

import {
  arrangeSidebar,
  captainBrief,
  captainGroup,
  orderSections,
  parseCaptainGroupName,
  partitionSidebar,
  partitionSidebarForLayout,
  placeBefore,
  previewText,
  resolveNextSidebarView,
  resolveSidebarNavItems,
  sortThreads,
  threadKeyOf,
  WORKING_KEY,
} from "./captains.logic";
import { loadClip, themeClipUrl } from "./backdrop/themeClips";
import { DEFAULT_ROUTINE, plannedRuns, routineSchedule } from "./routines";
import { DEFAULT_OPTIONS, Options as SidebarOptionsSchema } from "./sidebarOptions";
import { SPRITES } from "./sprites";

const NOW = "2026-12-20T12:00:00.000Z";
const LATER = "2026-12-20T13:00:00.000Z";

const thread = (id: string, extra: Record<string, unknown> = {}) =>
  ({
    id,
    environmentId: "mac",
    title: id,
    lineage: { parentThreadId: null, relationshipToParent: null },
    delegatedFrom: null,
    archivedAt: null,
    deletedAt: null,
    settledOverride: null,
    snoozedUntil: null,
    snoozedAt: null,
    pinnedAt: null,
    latestRun: null,
    runtime: null,
    createdAt: NOW,
    updatedAt: NOW,
    ...extra,
  }) as unknown as EnvironmentThreadShell;

const working = { latestRun: { runId: "r", status: "running" }, runtime: { status: "running" } };
const traits = {
  name: "studio",
  role: "Edits and sound",
  look: { name: "clapperboard", color: "purple" as const },
  section: null as string | null,
};
const captain = (id: string, section: string | null = null, extra = {}) =>
  thread(id, { group: captainGroup(ThreadId.make(id), { ...traits, section }), ...extra });
const crew = { group: captainGroup(ThreadId.make("cap"), traits) };
const growth = { group: { id: "g1", name: "Growth" } };
const ids = (threads: ReadonlyArray<EnvironmentThreadShell>) => threads.map((t) => t.id);
const partition = (
  threads: EnvironmentThreadShell[],
  options: Partial<Parameters<typeof partitionSidebar>[1]> = {},
) => partitionSidebar(threads, { now: NOW, showsInWorking: () => false, ...options });

describe("captains", () => {
  it("reads a captain back from its group", () => {
    expect(partition([captain("cap", "Growth")]).captains[0]).toMatchObject({
      role: "Edits and sound",
      look: traits.look,
      section: "Growth",
      tile: false,
    });
  });

  it("shows a pinned captain as a tile, out of its section", () => {
    const [cap] = partition([captain("cap", "Growth", { pinnedAt: NOW })]).captains;
    expect(cap).toMatchObject({ tile: true, section: null });
  });

  it("accepts group names that agents write by hand", () => {
    expect(parseCaptainGroupName("marketing")).toEqual({
      title: "marketing",
      role: "",
      section: null,
    });
    expect(parseCaptainGroupName("marketing @ Growth")).toMatchObject({ section: "Growth" });
  });

  it("always writes a group the server accepts", () => {
    const long = "x: y @ z ".repeat(30);
    const group = captainGroup(ThreadId.make("mcp:1"), {
      ...traits,
      name: long,
      role: long,
      section: long,
    });
    expect(() => Schema.decodeUnknownSync(ThreadGroup)(group)).not.toThrow();
    expect(group.id).toBe("captain-mcp-1");
    expect(parseCaptainGroupName(group.name).role).not.toBe("");
  });

  it("nests its crew from any machine, and leaves finished ones in Settled", () => {
    const { captains, heldKeys } = partition([
      captain("cap"),
      thread("here", crew),
      thread("there", { ...crew, environmentId: "server" }),
      thread("done", { ...crew, settledOverride: "settled" }),
    ]);
    expect(ids(captains[0]!.workers)).toEqual(["here", "there"]);
    expect(heldKeys.size).toBe(3);
  });

  it("keeps an archived captain's crew together under its name", () => {
    const { sections } = partition([captain("cap", null, { archivedAt: NOW }), thread("a", crew)]);
    expect(sections).toMatchObject([{ name: "studio", threads: [{ id: "a" }] }]);
  });

  it("tells the captain its own group and every look", () => {
    const threadId = ThreadId.make("cap");
    const brief = captainBrief({
      threadId,
      traits,
      job: "Edit videos",
      machine: "Mac",
      project: null,
      routine: null,
    });
    expect(brief).toContain(JSON.stringify(captainGroup(threadId, traits)));
    expect(brief).toContain(SPRITES.map(({ icon }) => icon).join(", "));
  });
});

describe("sections", () => {
  it("leaves ungrouped threads in Chats", () => {
    expect(partition([thread("a")]).held).toEqual([]);
  });

  it("joins groups and captains that name one section", () => {
    const { sections } = partition([
      thread("a", growth),
      thread("b", { group: { id: "g2", name: "growth" } }),
      captain("cap", "Growth"),
    ]);
    expect(sections).toHaveLength(1);
    expect(ids(sections[0]!.threads)).toEqual(["a", "b"]);
    expect(sections[0]!.captains.map(({ key }) => key)).toEqual(["mac:cap"]);
  });

  it("moves working threads out, but not captains, crews or threads told to stay", () => {
    const result = partition(
      [
        thread("chat", working),
        thread("sectioned", { ...growth, ...working }),
        thread("stays", { ...growth, ...working }),
        captain("cap", null, working),
        thread("crew", { ...crew, ...working }),
      ],
      { showsInWorking: (entry) => entry.id !== "stays" },
    );
    expect(ids(result.working)).toEqual(["chat", "sectioned"]);
    expect(ids(result.sections[0]!.threads)).toEqual(["stays"]);
    expect(ids(result.captains[0]!.workers)).toEqual(["crew"]);
  });

  it("follows the project filter", () => {
    const { held } = partition([thread("a", growth), thread("b", growth)], {
      inScope: (entry) => entry.id === "b",
    });
    expect(ids(held)).toEqual(["b"]);
  });

  it("keeps the user's order and empty sections, then adds new ones", () => {
    const { sections } = partition([
      thread("a", growth),
      thread("b", { group: { id: "g3", name: "Bugs" } }),
    ]);
    const names = orderSections(sections, ["ideas", "growth"], ["Ideas"]).map(({ name }) => name);
    expect(names).toEqual(["Ideas", "Growth", "Bugs"]);
  });

  it("sorts pinned threads first", () => {
    const list = [
      thread("old"),
      thread("new", { createdAt: LATER }),
      thread("pinned", { pinnedAt: NOW }),
    ];
    expect(ids(sortThreads(list, "recent"))).toEqual(["pinned", "new", "old"]);
  });
});

describe("arrangement", () => {
  const prefs: Parameters<typeof arrangeSidebar>[1] = {
    sort: "recent",
    sectionOrder: [],
    emptySections: [],
    captainOrder: [],
    sectionSort: () => ({}),
    isCollapsed: () => false,
    showsCrew: () => true,
  };
  const everything = () =>
    partition(
      [
        captain("cap", null, { pinnedAt: NOW }),
        thread("crew", crew),
        captain("row"),
        thread("busy", working),
        thread("a", growth),
        captain("lead", "Growth"),
      ],
      { showsInWorking: () => true },
    );

  it("lists the visible rows top to bottom", () => {
    const { tiles, rows, visibleKeys } = arrangeSidebar(everything(), prefs);
    expect([tiles.length, rows.length]).toEqual([1, 1]);
    expect(visibleKeys).toEqual(
      ["cap", "crew", "row", "busy", "lead", "a"].map((id) => `mac:${id}`),
    );
  });

  it("leaves out what is collapsed", () => {
    const { visibleKeys } = arrangeSidebar(everything(), {
      ...prefs,
      isCollapsed: (key) => key === WORKING_KEY || key === "growth",
      showsCrew: () => false,
    });
    expect(visibleKeys).toEqual(["mac:cap", "mac:row"]);
  });

  it("puts captains in the user's order, new ones last", () => {
    const { rows } = arrangeSidebar(partition([captain("new"), captain("a"), captain("b")]), {
      ...prefs,
      captainOrder: ["mac:b", "mac:a"],
    });
    expect(rows.map(({ key }) => key)).toEqual(["mac:b", "mac:a", "mac:new"]);
  });

  it("keeps a section's own order, with new threads on top", () => {
    const list = [thread("a"), thread("b", { pinnedAt: NOW }), thread("fresh")];
    const order = placeBefore(list.slice(0, 2).map(threadKeyOf), ["mac:b"], "mac:a");
    expect(ids(sortThreads(list, "manual", order))).toEqual(["fresh", "b", "a"]);
  });

  it("places several rows together, and at the end when nothing follows", () => {
    expect(placeBefore(["a", "b", "c", "d"], ["d", "a"], "c")).toEqual(["b", "d", "a", "c"]);
    expect(placeBefore(["a", "b"], ["a"], null)).toEqual(["b", "a"]);
  });

  it("previews a message as plain text", () => {
    expect(previewText("## Done\n\n- **Cut** the [intro](x.mp4)\n```sh\nls\n```")).toBe(
      "Done Cut the intro",
    );
  });
});

describe("routines", () => {
  const routine = (task: Partial<ScheduledTask>) => ({
    environmentId: EnvironmentId.make("mac"),
    task: { id: "t", enabled: true, nextRunAt: NOW, ...task } as ScheduledTask,
    timeZone: "UTC",
  });
  const week = Date.parse(NOW) + 7 * 86_400_000;

  it("plans weekday runs and skips the weekend", () => {
    // 2026-12-21 is a Monday.
    const runs = plannedRuns(
      [
        routine({
          schedule: routineSchedule(DEFAULT_ROUTINE),
          nextRunAt: "2026-12-21T09:00:00.000Z",
        }),
      ],
      week,
    );
    expect(runs.map(({ at }) => new Date(at).getUTCDay())).toEqual([1, 2, 3, 4, 5]);
  });

  it("counts a task that repeats within a day once a day", () => {
    const schedule = routineSchedule({ ...DEFAULT_ROUTINE, cadence: "hourly", everyHours: 4 });
    expect(plannedRuns([routine({ schedule })], week)).toHaveLength(7);
  });

  it("leaves out paused tasks", () => {
    const schedule = routineSchedule(DEFAULT_ROUTINE);
    expect(plannedRuns([routine({ schedule, enabled: false })], week)).toEqual([]);
  });
});

describe("navigation and classic layout", () => {
  it("always includes an All threads item so users can leave Inbox, Active work, or Calendar", () => {
    const items = resolveSidebarNavItems([], "inbox");
    expect(items[0]).toEqual({ id: "all", view: null, label: "All threads" });
    expect(items.map((item) => item.id)).toEqual(["all", "inbox", "active", "calendar"]);
    expect(resolveNextSidebarView("inbox", null)).toBeNull();
    expect(resolveNextSidebarView("inbox", "inbox")).toBeNull();
    expect(resolveNextSidebarView(null, "calendar")).toBe("calendar");
  });

  it("keeps All threads visible when some views are hidden", () => {
    const items = resolveSidebarNavItems(["active", "calendar"], "inbox");
    expect(items.map((item) => item.id)).toEqual(["all", "inbox"]);
  });

  it("defaults sidebar layout to classic T3 and preserves legacy stored options", () => {
    expect(DEFAULT_OPTIONS.layout).toBe("classic");
    const decoded = Schema.decodeUnknownSync(SidebarOptionsSchema)({
      sort: "recent",
      crews: false,
      icons: true,
    });
    expect(decoded.layout).toBe("classic");
  });

  it("holds zero threads out of T3's native list in classic layout mode", () => {
    const threads = [
      captain("cap"),
      thread("crew", crew),
      thread("busy", working),
      thread("a", growth),
      thread("loose"),
    ];
    const classic = partitionSidebarForLayout("classic", threads, {
      now: NOW,
      showsInWorking: () => true,
    });
    expect(classic.held).toEqual([]);
    expect(classic.heldKeys.size).toBe(0);
    expect(classic.sections).toEqual([]);
    expect(classic.working).toEqual([]);

    const captainsMode = partitionSidebarForLayout("captains", threads, {
      now: NOW,
      showsInWorking: () => true,
    });
    expect(captainsMode.held.length).toBeGreaterThan(0);
  });
});

// The themes live in the t3-custom-ui repository, not in the T3 Code checkout these tests run in.
// rebuild.sh passes the repository's path; without it there are no themes to read.
const customUiRoot = process.env.T3_CUSTOM_UI_ROOT;

describe.skipIf(!customUiRoot)("Theme files", () => {
  it("uses responsive planet framing without an opaque center veil and passes T3 CSS safety checks", () => {
    const moonlightPath = `${customUiRoot}/theme/moonlight.json`;
    const theme = JSON.parse(readFileSync(moonlightPath, "utf8")) as { css: string };
    expect(themeCssLoadsRemoteFiles(theme.css)).toBe(false);
    expect(theme.css).toContain("var(--theme-background-image)");
    expect(theme.css).toContain('[data-workspace-area="conversation"]');
    expect(theme.css).toContain('[data-workspace-area="home"]');
    // Must not cover normal viewports with the 86% opaque center scrim or 2560px/-150px crop.
    expect(theme.css).not.toContain("rgba(12,13,14,.86)");
    expect(theme.css).not.toContain("2560px");
    expect(theme.css).not.toContain("bottom -150px");
  });

  it("validates Abyssal Ocean theme uses dark ocean panels and centered black hole background", () => {
    const abyssalPath = `${customUiRoot}/theme/abyssal-ocean.json`;
    const theme = JSON.parse(readFileSync(abyssalPath, "utf8")) as {
      name: string;
      appearance: string;
      canvas: string;
      colors: { sidebar: string; surface: string };
      css: string;
    };
    expect(theme.name).toBe("Abyssal Ocean");
    expect(theme.appearance).toBe("dark");
    expect(themeCssLoadsRemoteFiles(theme.css)).toBe(false);
    expect(theme.css).toContain("var(--theme-background-image)");
    expect(theme.css).toContain('[data-workspace-area="conversation"]');
    expect(theme.css).toContain('[data-workspace-area="home"]');
    expect(theme.css).toContain("center center / cover no-repeat");
    // The clip moves, so the still under it must line up with the clip's first frame.
    expect(theme.css).not.toContain("abyssal-orbit");
    expect(theme.css).toContain('[data-message-role="assistant"] .chat-markdown');
    expect(theme.css).toContain("rgba(5,11,20,.84)");
    // Blurs over the clip are redone for every video frame.
    expect(theme.css).not.toMatch(/backdrop-filter\s*:/);
    expect(theme.css).toContain(".lucide-brain");
    expect(theme.canvas).toBe("#050a11");
    expect(theme.colors.sidebar).toBe("#050a12");
  });
});

describe("Theme backdrop clips", () => {
  it("has a clip for Abyssal Ocean and none for other themes", () => {
    expect(themeClipUrl("abyssal-ocean")).toMatch(/abyssal-ocean.*\.webm/);
    expect(themeClipUrl("moonlight")).toBeUndefined();
    expect(themeClipUrl(undefined)).toBeUndefined();
  });

  it("downloads a clip once, and again after a failure", async () => {
    const fetchClip = vi
      .spyOn(globalThis, "fetch")
      .mockImplementationOnce(async () => new Response(null, { status: 404 }))
      .mockImplementation(async () => new Response("clip"));
    try {
      await expect(loadClip("/clip.webm")).rejects.toThrow("404");
      const url = await loadClip("/clip.webm");
      expect(url).toMatch(/^blob:/);
      expect(await loadClip("/clip.webm")).toBe(url);
      expect(fetchClip).toHaveBeenCalledTimes(2);
      URL.revokeObjectURL(url);
    } finally {
      fetchClip.mockRestore();
    }
  });

  it("animates by default, also for options saved before the setting existed", () => {
    const saved = { sort: "recent", crews: false, icons: true };
    expect(Schema.decodeUnknownSync(SidebarOptionsSchema)(saved).backdropMotion).toBe(true);
    expect(DEFAULT_OPTIONS.backdropMotion).toBe(true);
  });

  it("is mounted in the conversation and home areas", () => {
    for (const file of ["../ChatView.tsx", "../NoProjectsHero.tsx"]) {
      expect(readFileSync(new URL(file, import.meta.url), "utf8")).toContain("<ThemeBackdrop />");
    }
  });
});

describe("Sidebar Rules of Hooks safety", () => {
  it("never calls React hooks conditionally in Sidebar.tsx when toggling layout modes", () => {
    const sidebarSource = readFileSync(new URL("../Sidebar.tsx", import.meta.url), "utf8");
    // Reproduces the crash when switching T3 Classic -> Captains:
    // `!captainsLayout && useClientSettings(...)` short-circuits the hook call on layout toggle.
    expect(sidebarSource).not.toMatch(/!captainsLayout\s*&&\s*use[A-Z]\w*\s*\(/);
    expect(sidebarSource).not.toMatch(/isCaptainsLayout\s*&&\s*use[A-Z]\w*\s*\(/);
  });
});
