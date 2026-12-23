import { useEffect, useRef, useState, useSyncExternalStore } from "react";

import { useMediaQuery } from "~/hooks/useMediaQuery";
import { useSidebarOptions } from "../sidebarOptions";
import { loadClip, themeClipUrl } from "./themeClips";

/** Slows the clip down. It also shows fewer frames a second, so slower costs less. */
const PLAYBACK_RATE = 0.5;

function subscribeThemeId(onChange: () => void): () => void {
  const observer = new MutationObserver(onChange);
  observer.observe(document.documentElement, { attributeFilter: ["data-theme-id"] });
  return () => observer.disconnect();
}

const readThemeId = () => document.documentElement.dataset.themeId;

/** The active theme's clip, if it has one. */
export function useThemeClip(): string | undefined {
  return themeClipUrl(useSyncExternalStore(subscribeThemeId, readThemeId, () => undefined));
}

/**
 * Plays the active theme's looping clip behind a workspace area. The theme's CSS paints a still of
 * the clip's first frame underneath, which shows while the clip loads, if it cannot play, and
 * whenever the user turns the animation off or the system asks for reduced motion.
 */
export function ThemeBackdrop() {
  const clip = useThemeClip();
  const { options } = useSidebarOptions();
  const reducedMotion = useMediaQuery("(prefers-reduced-motion: reduce)");
  if (clip === undefined || reducedMotion || !options.backdropMotion) return null;
  return <BackdropVideo key={clip} clip={clip} />;
}

function BackdropVideo({ clip }: { readonly clip: string }) {
  const videoRef = useRef<HTMLVideoElement>(null);
  const [src, setSrc] = useState<string | null>(null);

  useEffect(() => {
    let mounted = true;
    loadClip(clip).then(
      (url) => mounted && setSrc(url),
      () => {
        // The still stays. The next mount tries again.
      },
    );
    return () => {
      mounted = false;
    };
  }, [clip]);

  // A hidden window has nothing to show, so it should not decode.
  useEffect(() => {
    const video = videoRef.current;
    if (!video || src === null) return;
    // Loading a source resets the rate to the default one.
    video.defaultPlaybackRate = PLAYBACK_RATE;
    video.playbackRate = PLAYBACK_RATE;
    const page = video.ownerDocument;
    const sync = () => {
      if (page.hidden) video.pause();
      else video.play().catch(() => {});
    };
    sync();
    page.addEventListener("visibilitychange", sync);
    return () => page.removeEventListener("visibilitychange", sync);
  }, [src]);

  if (src === null) return null;
  return (
    <video
      ref={videoRef}
      src={src}
      data-theme-backdrop
      aria-hidden
      tabIndex={-1}
      muted
      loop
      playsInline
      disablePictureInPicture
      disableRemotePlayback
      onError={() => setSrc(null)}
      // Above the still (same z-index, earlier in the tree) and below the theme's shade at -1.
      style={{
        position: "absolute",
        inset: 0,
        zIndex: -2,
        width: "100%",
        height: "100%",
        objectFit: "cover",
        pointerEvents: "none",
      }}
    />
  );
}
