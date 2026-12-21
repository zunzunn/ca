#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=Friday.app
mkdir -p "$app/Contents/MacOS" .build
swiftc -target "$(uname -m)-apple-macosx14.0" -parse-as-library -O Assistant.swift Brain.swift Local.swift Session.swift NIM.swift Voice.swift Workspace.swift Friday.swift -o .build/Friday
cp Info.plist "$app/Contents/"
cp .build/Friday Friday
cp Friday "$app/Contents/MacOS/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
