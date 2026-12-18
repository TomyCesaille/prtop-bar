#!/bin/sh
# Builds dist/PrtopBar.app: a release build, its icon drawn by the app itself,
# signed ad hoc for this Mac. Arguments go to `swift build`, such as
# --disable-sandbox where the build already runs in a sandbox.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --product PrtopBar "$@"
binary="$(swift build -c release --show-bin-path "$@")/PrtopBar"

app=dist/PrtopBar.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/PrtopBar"
cp Resources/Info.plist "$app/Contents/Info.plist"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
"$binary" --icon "$work/icon.png"
iconset="$work/AppIcon.iconset"
mkdir "$iconset"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$work/icon.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "$work/icon.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"

codesign --force --sign - --timestamp=none "$app"
echo "built $app"
