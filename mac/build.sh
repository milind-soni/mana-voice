#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/build/Mana.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$PWD/build/ModuleCache"
export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
cp Info.plist "$app/Contents/"
/usr/libexec/PlistBuddy -c "Add :ManaHome string $(cd .. && pwd)" "$app/Contents/Info.plist"
xcrun swift -module-cache-path build/ModuleCache assets/icon.swift
../.venv/bin/python pack_icon.py
cp build/AppIcon.icns assets/Mascot.png assets/Star.png assets/Orange.png "$app/Contents/Resources/"
xcrun swiftc -O -swift-version 5 -target arm64-apple-macos14.0 -parse-as-library -o "$app/Contents/MacOS/Mana" *.swift
codesign --force --sign "Apple Development:" --timestamp=none "$app"
codesign --verify --strict "$app"
