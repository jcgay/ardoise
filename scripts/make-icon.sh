#!/usr/bin/env bash
# Regenerates Support/Icon/AppIcon.icns from Support/Icon/AppIcon.svg (needs ImageMagick).
set -euo pipefail
cd "$(dirname "$0")/.."

iconset="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    magick -background none Support/Icon/AppIcon.svg -resize "${size}x${size}" "$iconset/icon_${size}x${size}.png"
    magick -background none Support/Icon/AppIcon.svg -resize "$((size * 2))x$((size * 2))" "$iconset/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$iconset" -o Support/Icon/AppIcon.icns
echo Support/Icon/AppIcon.icns
