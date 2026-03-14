#!/bin/zsh

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

LOG_FILE="${TMPDIR:-/tmp}/swiftdex-build.log"
SDK_PATH="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
BUILD_DIR="$ROOT_DIR/.build/arm64-apple-macosx/debug"
LINK_FILE="$BUILD_DIR/Swiftdex.product/Objects.LinkFileList"
MODULE_FILE="$BUILD_DIR/Modules/Swiftdex.swiftmodule"
XCODE_SWIFT="/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
SWIFTC="$XCODE_SWIFT"
TOOLCHAIN_ROOT="$("$SWIFTC" -print-target-info | sed -n 's/.*"runtimeResourcePath"[[:space:]]*:[[:space:]]*"\(.*\)\/usr\/lib\/swift".*/\1/p')"
RUNTIME_DIR="$(find "$TOOLCHAIN_ROOT/usr/lib" -maxdepth 1 -type d -name 'swift-*' | sort | tail -n 1)/macosx"
OUTPUT_BIN="$BUILD_DIR/Swiftdex"

if TOOLCHAINS=XcodeDefault xcrun swift build >"$LOG_FILE" 2>&1; then
  cat "$LOG_FILE"
  exit 0
fi

if ! rg -q -- '-no_warn_duplicate_libraries' "$LOG_FILE"; then
  cat "$LOG_FILE"
  exit 1
fi

cat "$LOG_FILE"
echo
echo "Detected Command Line Tools linker incompatibility. Applying manual link fallback..."

"$SWIFTC" \
  -L "$BUILD_DIR" \
  -o "$OUTPUT_BIN" \
  -module-name Swiftdex \
  -emit-executable \
  -Xlinker -alias \
  -Xlinker _Swiftdex_main \
  -Xlinker _main \
  -Xlinker -rpath \
  -Xlinker @loader_path \
  @"$LINK_FILE" \
  -Xlinker -rpath \
  -Xlinker "$RUNTIME_DIR" \
  -target arm64-apple-macosx14.0 \
  -Xlinker -add_ast_path \
  -Xlinker "$MODULE_FILE" \
  -I "$TOOLCHAIN_ROOT/usr/lib/swift/macosx/testing" \
  -L "$TOOLCHAIN_ROOT/usr/lib/swift/macosx/testing" \
  -sdk "$SDK_PATH" \
  -g

echo "Built $OUTPUT_BIN"
