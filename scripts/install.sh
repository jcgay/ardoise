#!/usr/bin/env bash
# Builds Ardoise and installs it in /Applications, replacing and restarting a running copy.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/bundle.sh
target="/Applications/Ardoise.app"

# Quit gracefully so the running copy does not keep the old binary alive.
osascript -e 'quit app id "fr.jcgay.ardoise"' 2>/dev/null || true
# Bounded: a dev build (`swift run Ardoise`) or a modal alert does not quit by bundle id.
for _ in $(seq 50); do pgrep -xq Ardoise || break; sleep 0.2; done
if pgrep -xq Ardoise; then echo "Ardoise is still running: quit it and run again." >&2; exit 1; fi

rm -rf "$target"
ditto build/Ardoise.app "$target"
# Refresh Launch Services so Finder, Spotlight and the Dock pick up the new icon and Info.plist.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$target"
mkdir -p "$HOME/.local/bin"
ln -sf "$target/Contents/Helpers/ardoise" "$HOME/.local/bin/ardoise"
open "$target"
echo "Installed $target"
