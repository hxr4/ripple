#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
swiftc Sources/Ripple/{PermanentPins,Vault,History,Tools,Privacy}.swift Tests/Hardware/main.swift -o "$tmp/hardware"
"$tmp/hardware"
