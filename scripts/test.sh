#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
swiftc -D RIPPLE_TESTS Sources/Ripple/PermanentPins.swift Sources/Ripple/Vault.swift Sources/Ripple/Privacy.swift Sources/Ripple/History.swift Sources/Ripple/Tools.swift Tests/main.swift -o "$tmp/tests"
"$tmp/tests"
