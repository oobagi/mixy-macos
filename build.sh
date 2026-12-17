#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.4
mkdir -p .build
stage=$(mktemp -d .build/stage.XXXXXX)
app="$stage/Mixy.app"
bin="$app/Contents/MacOS"
mkdir -p "$bin" "$app/Contents/Resources" .build/Mixy.iconset
swiftc Sources/MixyMark.swift Tools/main.swift -o .build/make-icon
.build/make-icon
iconutil -c icns .build/Mixy.iconset -o "$app/Contents/Resources/Mixy.icns"
cp Info.plist "$app/Contents/"

read -ra archs <<< "${ARCHS:-$(uname -m)}"
slices=()
for arch in "${archs[@]}"; do
    target="$arch-apple-macosx$MACOSX_DEPLOYMENT_TARGET"
    mkdir -p ".build/$arch"
    clang -target "$target" -O2 -fobjc-arc -c Sources/Audio.m -o ".build/$arch/Audio.o"
    swiftc -target "$target" -parse-as-library -O -whole-module-optimization -import-objc-header Sources/Audio.h \
        Sources/*.swift ".build/$arch/Audio.o" -framework CoreAudio -o ".build/$arch/Mixy"
    slices+=(".build/$arch/Mixy")
done
lipo -create "${slices[@]}" -output "$bin/Mixy"

strip -x "$bin/Mixy"

sign=(codesign --force --sign "${SIGN_IDENTITY:--}")
if [[ -n "${SIGN_IDENTITY:-}" ]]; then sign+=(--options runtime --timestamp); fi
"${sign[@]}" "$app"
if [[ -d .build/Mixy.app ]]; then mv .build/Mixy.app "$stage/previous.bundle"; fi
mv "$app" .build/Mixy.app
