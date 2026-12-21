#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
unset NVIDIA_API_KEY
for suite in SafetyTests FlowTests ArchiveTests SessionTests WorkflowTests; do
    swiftc -module-cache-path "${TMPDIR:-/tmp}/computer-assistant-module-cache" -parse-as-library -D TESTING Assistant.swift Brain.swift Local.swift NIM.swift Session.swift "$suite.swift" -o "$build/$suite"
    "$build/$suite"
done
