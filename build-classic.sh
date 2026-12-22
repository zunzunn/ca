#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=.build/Friday-classic.app
mkdir -p "$app/Contents/MacOS" .build
swiftc -target "$(uname -m)-apple-macosx14.0" -parse-as-library -O Assistant.swift Brain.swift Local.swift Session.swift NIM.swift Voice.swift Workspace.swift Friday.swift -o .build/Friday
mkdir -p .build/Friday.iconset "$app/Contents/Resources"
swift Icon.swift .build/Friday.iconset
iconutil -c icns .build/Friday.iconset -o "$app/Contents/Resources/Friday.icns"
cp Info.plist "$app/Contents/"
cp .build/Friday Friday
cp Friday "$app/Contents/MacOS/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
