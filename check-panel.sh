#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .build
swiftc -parse-as-library -D TESTING Assistant.swift Brain.swift Local.swift NIM.swift Session.swift Friday.swift Voice.swift PanelTests.swift -o .build/panel
.build/panel
