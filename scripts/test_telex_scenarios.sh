#!/usr/bin/env bash
# Run all Telex unit + composition scenario tests.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
swift test --package-path KMKeyEngine
