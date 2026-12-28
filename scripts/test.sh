#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
swiftc Sources/Ripple/Privacy.swift Sources/Ripple/History.swift Tests/main.swift -o "$tmp/tests"
"$tmp/tests"
