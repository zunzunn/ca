#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
unset NVIDIA_API_KEY
for suite in SafetyTests FlowTests ArchiveTests; do
    swiftc -module-cache-path "${TMPDIR:-/tmp}/computer-assistant-module-cache" -parse-as-library -D TESTING Assistant.swift NIM.swift "$suite.swift" -o "$build/$suite"
    "$build/$suite"
done
