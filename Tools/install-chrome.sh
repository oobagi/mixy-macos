#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
host="$HOME/Applications/Mixy.app/Contents/MacOS/MixyChrome"
test -x "$host"
root="${1:-$HOME/Library/Application Support/Google/Chrome}"
folder="$root/NativeMessagingHosts"
mkdir -p "$folder"
cat > "$folder/local.mixy.chrome.json" <<JSON
{
  "name": "local.mixy.chrome",
  "description": "Mixy local volume controls",
  "path": "$host",
  "type": "stdio",
  "allowed_origins": ["chrome-extension://dbkhpjkhikfkllggboepaimdlbpfgggg/"]
}
JSON
if [ "$#" -eq 0 ]; then
  ditto Chrome "$HOME/Library/Application Support/Mixy/Chrome"
fi
