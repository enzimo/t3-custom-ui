import abyssalOceanClip from "./abyssal-ocean.webm";

/** Looping clips by theme id. Rendered by tools/blackhole/render.sh. */
const THEME_CLIPS = new Map<string, string>([["abyssal-ocean", abyssalOceanClip]]);

export function themeClipUrl(themeId: string | undefined): string | undefined {
  return themeId === undefined ? undefined : THEME_CLIPS.get(themeId);
}

const loads = new Map<string, Promise<string>>();

/**
 * Resolves to a blob URL for the clip, downloaded once per window. The desktop app's t3code://
 * protocol ignores Range requests, so a video that streams from it cannot seek back to loop.
 */
export function loadClip(clip: string): Promise<string> {
  let load = loads.get(clip);
  if (load === undefined) {
    load = fetch(clip).then(async (response) => {
      if (!response.ok) throw new Error(`Theme clip failed to load: ${response.status}`);
      return URL.createObjectURL(await response.blob());
    });
    loads.set(clip, load);
    load.catch(() => loads.delete(clip));
  }
  return load;
}
