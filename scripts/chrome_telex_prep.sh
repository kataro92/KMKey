#!/usr/bin/env bash
# Chrome omnibox Telex regression harness (requires KMKey running + Chrome DevTools MCP or CDP).
# This script prepares mode/focus/typing; the agent reads omnibox value via Chrome MCP.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="/tmp/kmkey_type"
swiftc -O "$ROOT/scripts/kmkey_type.swift" -o "$BIN"

"$BIN" set VI
sleep 0.4
"$BIN" cmdl
sleep 0.2
"$BIN" selectall
sleep 0.1
# Clear with backspaces if needed — select-all + type overwrites in omnibox when we type

echo "ready mode=VI omnibox-focused"
