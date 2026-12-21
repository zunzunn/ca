#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .build
swiftc -parse-as-library -D TESTING Assistant.swift Brain.swift Local.swift NIM.swift Session.swift VisionCheck.swift -o .build/vision
.build/vision
