#!/bin/zsh

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT_DIR/scripts/build-swiftdex.sh"
exec "$ROOT_DIR/.build/arm64-apple-macosx/debug/Swiftdex"
