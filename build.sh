#!/bin/bash
set -eu
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.4
app=.build/Mixy.app
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources" .build/Mixy.iconset
swiftc Sources/MixyMark.swift Tools/main.swift -o .build/make-icon
.build/make-icon
iconutil -c icns .build/Mixy.iconset -o "$app/Contents/Resources/Mixy.icns"
cp Info.plist "$app/Contents/"
clang -O2 -fobjc-arc -c Sources/Audio.m -o .build/Audio.o
swiftc -parse-as-library -O -import-objc-header Sources/Audio.h Sources/*.swift .build/Audio.o -framework CoreAudio -o "$app/Contents/MacOS/Mixy"
clang -Os Tools/ChromeHost.c -o "$app/Contents/MacOS/MixyChrome"
codesign --force --sign "${SIGN_IDENTITY:--}" "$app/Contents/MacOS/MixyChrome"
codesign --force --sign "${SIGN_IDENTITY:--}" "$app"
