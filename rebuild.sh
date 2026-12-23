#!/usr/bin/env bash
# Fast incremental rebuild after tweaking src/captains/ or theme/ in this workspace.
# Syncs src/captains into ~/t3code-captains, runs Captains unit tests, and rebuilds dist/.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dir="${CAPTAINS_DIR:-$HOME/t3code-captains}"
themes="$HOME/.t3/userdata/themes"

[ -d "$dir/apps/web" ] || {
  echo "Missing build checkout at $dir. Run ./install.sh first." >&2
  exit 1
}

echo "Syncing src/captains -> $dir/apps/web/src/components/captains"
rm -rf "$dir/apps/web/src/components/captains"
cp -R "$here/src/captains" "$dir/apps/web/src/components/captains"

echo "Running Captains unit tests..."
(cd "$dir/apps/web" && T3_CUSTOM_UI_ROOT="$here" ./node_modules/.bin/vp test run --project unit src/components/captains/captains.logic.test.ts)

echo "Building custom frontend -> $dir/dist"
(cd "$dir/apps/web" && T3CODE_WEB_SOURCEMAP=0 ./node_modules/.bin/vp build --outDir "$dir/dist" --emptyOutDir)

if [ "${SYNC_THEME:-0}" = "1" ]; then
  mkdir -p "$themes"
  cp "$here"/theme/* "$themes/"
  echo "Updated themes in $themes"
fi

echo "Done! Reload T3 Code (or point View -> Use Custom Frontend... to $dir/dist)."
