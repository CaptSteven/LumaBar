#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

case "${1:-}" in
    ""|--preview|--test) ;;
    *) echo "Usage: ./build.sh [--preview | --test]" >&2; exit 2 ;;
esac

mkdir -p build
target="$(uname -m)-apple-macosx26.0"
src=(Engine.swift Review.swift Model.swift Aurora.swift Panel.swift)

# All cleanup tests operate on fixtures in a unique temporary directory.
swiftc -target "$target" Engine.swift Review.swift tests/Checks.swift -o build/check
build/check
if [[ ${1:-} == --test ]]; then exit 0; fi

icon=Assets/AppIcon.icns
if [[ ${1:-} == --preview ]]; then
    swiftc -target "$target" "$src[@]" tests/Preview.swift -o build/preview
    build/preview
    mkdir -p build/AppIcon.iconset
    for n in 16 32 128 256 512; do
        sips -z "$n" "$n" build/art.png --out "build/AppIcon.iconset/icon_${n}x${n}.png" >/dev/null
        sips -z "$((2*n))" "$((2*n))" build/art.png --out "build/AppIcon.iconset/icon_${n}x${n}@2x.png" >/dev/null
    done
    icon=build/AppIcon.icns
    python3 tests/pack-icon.py "$icon"
fi

app="build/澄空.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$icon" "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/Info.plist"
swiftc -target "$target" -O -whole-module-optimization "$src[@]" Main.swift -o "$app/Contents/MacOS/LumaBar"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
echo "Built $app"
