#!/usr/bin/env bash
# Renders the Abyssal Ocean black hole: the looping clip and the still of its first frame.
#   ./render.sh                    full quality, about 25 minutes on an M1 Max
#   REENCODE=1 CRF=30 ./render.sh  re-encode the clip from the last render's master
# Needs macOS (Metal, swiftc), cwebp, and ffmpeg with libx265 and libvpx-vp9.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
work="${WORK:-${TMPDIR:-/tmp}/abyssal-blackhole}"
width=2560 height=1440 fps=30 seconds=48 spp="${SPP:-9}"
frames=$((fps * seconds))
# How long one loop takes in the shader's own time. Orbit speeds in blackhole.metal count on it, so
# make the clip slower with more seconds, not a longer loop.
loop=24
clip="$repo/src/captains/backdrop/abyssal-ocean.webm"
still="$repo/theme/abyssal-ocean.webp"
mkdir -p "$work"

raw=(-f rawvideo -pix_fmt rgb48le -s "${width}x${height}" -r "$fps" -i -)
tags=(-color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv)
# 10-bit VP9: no banding in the dark sky, decoded in hardware on Apple silicon and in software elsewhere.
# One keyframe, because a loop only ever seeks to its start and extra keyframes make the picture pulse.
vp9=(-an -c:v libvpx-vp9 -profile:v 2 -pix_fmt yuv420p10le -crf "${CRF:-34}" -b:v 0 -g "$frames"
  -deadline good -cpu-used 2 -row-mt 1 -tile-columns 2 -threads 8 -lag-in-frames 25 "${tags[@]}")

if [ "${REENCODE:-0}" = 1 ]; then
  ffmpeg -y -loglevel error -i "$work/master.mkv" "${vp9[@]}" "$clip"
else
  swiftc -O "$here/render.swift" -o "$work/render"
  "$work/render" "$here/blackhole.metal" "$width" "$height" 32 "$((frames / loop))" "$loop" 0 1 |
    ffmpeg -y -loglevel error "${raw[@]}" -pix_fmt rgb24 "$work/still.png"
  cwebp -quiet -q 90 -m 6 -sharp_yuv "$work/still.png" -o "$still"

  "$work/render" "$here/blackhole.metal" "$width" "$height" "$spp" "$((frames / loop))" "$loop" 0 "$frames" |
    ffmpeg -y -loglevel error "${raw[@]}" \
      -filter_complex "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p10le,split[m][v]" \
      -map "[m]" -c:v libx265 -preset ultrafast -crf 5 -x265-params log-level=error "${tags[@]}" "$work/master.mkv" \
      -map "[v]" "${vp9[@]}" "$work/clip.webm"
  mv "$work/clip.webm" "$clip"
fi
ls -lh "$still" "$clip"
