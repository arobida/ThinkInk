#!/usr/bin/env bash
# Build ThinkInk (Debug) and install it on a connected device.
# Usage: scripts/install-device.sh [device-udid]   (default: first connected iPhone)
set -euo pipefail
cd "$(dirname "$0")/.."

device="${1:-$(xcrun devicectl list devices 2>/dev/null | awk '/(available \(paired\)|connected)/ && /iPhone/ && /physical/ {for (i=1;i<=NF;i++) if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$/) {print $i; exit}}')}"
[ -n "$device" ] || { echo "No available paired iPhone found. Connect/unlock it or pass a UDID." >&2; exit 1; }

xcodegen generate
xcodebuild -scheme ThinkInk -configuration Debug -destination "id=$device" \
  -derivedDataPath build/device -allowProvisioningUpdates -quiet build
xcrun devicectl device install app --device "$device" build/device/Build/Products/Debug-iphoneos/ThinkInk.app
