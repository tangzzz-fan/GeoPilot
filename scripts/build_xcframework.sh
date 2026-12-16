#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CRATE_DIR="$ROOT_DIR/rust/geopilot_core"
OUT_DIR="$ROOT_DIR/Frameworks"
XCFRAMEWORK="$OUT_DIR/GeoPilotCore.xcframework"

mkdir -p "$OUT_DIR"

echo "==> Building geopilot_core for aarch64-apple-ios (device)..."
cargo build --manifest-path "$CRATE_DIR/Cargo.toml" --release --target aarch64-apple-ios

echo "==> Building geopilot_core for aarch64-apple-ios-sim (simulator)..."
cargo build --manifest-path "$CRATE_DIR/Cargo.toml" --release --target aarch64-apple-ios-sim

echo "==> Creating GeoPilotCore.xcframework..."
rm -rf "$XCFRAMEWORK"
xcodebuild -create-xcframework \
  -library "$CRATE_DIR/target/aarch64-apple-ios/release/libgeopilot_core.a" \
  -headers "$CRATE_DIR/include" \
  -library "$CRATE_DIR/target/aarch64-apple-ios-sim/release/libgeopilot_core.a" \
  -headers "$CRATE_DIR/include" \
  -output "$XCFRAMEWORK"

echo "==> Built: $XCFRAMEWORK"
