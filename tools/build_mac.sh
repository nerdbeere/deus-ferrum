#!/bin/bash
# Builds the game for macOS: tools/build_mac.sh [output folder]
# Needs Godot 4.8 with its export templates, and both Rust targets for Macs.
# Settings: GODOT (program), TEMPLATE (macos.zip, if it is not installed in Godot),
# TARGETS (only some of the Rust targets, for a quick test).
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-build}"
godot="${GODOT:-godot}"
mkdir -p "$out"
touch "$out/.gdignore"

read -ra targets <<< "${TARGETS:-aarch64-apple-darwin x86_64-apple-darwin}"
libraries=()
for target in "${targets[@]}"; do
	(cd rust && cargo build --release --locked -p hb-godot --target "$target")
	libraries+=("rust/target/$target/release/libhb_godot.dylib")
done
mkdir -p rust/target/release
lipo -create "${libraries[@]}" -output rust/target/release/libhb_godot.dylib

presets="$(mktemp)"
cp export_presets.cfg "$presets"
trap 'cp "$presets" export_presets.cfg' EXIT
if [ -n "${TEMPLATE:-}" ]; then
	sed -i '' "s|^binary_format/architecture=\"universal\"|&\ncustom_template/release=\"$TEMPLATE\"|" export_presets.cfg
fi
"$godot" --headless --path . --import
"$godot" --headless --path . --export-release macOS "$out/export.zip"

# Godot signs each file on its own. Sign again as a whole, or macOS calls it damaged.
work="$(mktemp -d)"
ditto -x -k "$out/export.zip" "$work"
rm "$out/export.zip"
app="$(find "$work" -maxdepth 1 -name '*.app')"
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
rm -f "$out/deus-ferrum-macos.zip"
ditto -c -k --keepParent "$app" "$out/deus-ferrum-macos.zip"
rm -rf "$work"
ls -la "$out"
