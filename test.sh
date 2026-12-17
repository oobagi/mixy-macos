#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
clang -O2 -fobjc-arc Tests/Render.m -framework Foundation -framework CoreAudio -o .build/render-test
.build/render-test
clang -fobjc-arc Tests/Monitor.m Sources/Audio.m -framework Foundation -framework AVFoundation -framework CoreAudio -o .build/monitor-test
.build/monitor-test
swiftc Sources/Mixer.swift Tests/Master.swift -o .build/master-test
.build/master-test
swiftc Sources/Updater.swift Tests/UpdateTest.swift -o .build/update-test-bin
.build/update-test-bin
