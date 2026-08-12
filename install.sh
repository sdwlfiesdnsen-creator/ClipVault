#!/bin/bash
# ClipVault installer — downloads the latest release and installs it.
# Usage:  curl -fsSL https://raw.githubusercontent.com/sdwlfiesdnsen-creator/ClipVault/main/install.sh | bash
set -e
TMP=$(mktemp -d)
echo "→ Downloading ClipVault…"
curl -fsSL -o "$TMP/ClipVault.zip" "https://github.com/sdwlfiesdnsen-creator/ClipVault/releases/latest/download/ClipVault.zip"
echo "→ Installing to /Applications…"
ditto -xk "$TMP/ClipVault.zip" "$TMP"
killall ClipVault 2>/dev/null || true
rm -rf /Applications/ClipVault.app
mv "$TMP/ClipVault.app" /Applications/
xattr -cr /Applications/ClipVault.app
rm -rf "$TMP"
open /Applications/ClipVault.app
echo "✓ Done! Look for the paperclip in your menu bar. Press ⌘⇧V anywhere."
