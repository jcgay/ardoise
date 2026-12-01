#!/usr/bin/env bash
# Builds Ardoise in release mode and wraps the executable into a signed .app bundle.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
bin_dir="$(swift build -c release --show-bin-path)"
app="build/Ardoise.app"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/Ardoise" "$app/Contents/MacOS/"
# Not next to Ardoise as `ardoise`: the file system ignores case.
mkdir -p "$app/Contents/Helpers"
cp "$bin_dir/ArdoiseCLI" "$app/Contents/Helpers/ardoise"
cp Support/Info.plist "$app/Contents/"
cp Support/Icon/AppIcon.icns "$app/Contents/Resources/"
# SwiftPM resource bundles (e.g. KeyboardShortcuts localizations) must sit in Resources.
find "$bin_dir" -maxdepth 1 -name '*.bundle' -exec cp -R {} "$app/Contents/Resources/" \;

# TCC permissions are bound to the signature: a stable identity keeps them across rebuilds.
if security find-identity -p codesigning | grep -q '"Ardoise Dev"'; then
    codesign --force --deep -s "Ardoise Dev" "$app"
else
    echo "warning: no 'Ardoise Dev' certificate, signing ad hoc; Accessibility and Automation permissions will reset on each rebuild" >&2
    codesign --force --deep -s - "$app"
fi
echo "$app"
