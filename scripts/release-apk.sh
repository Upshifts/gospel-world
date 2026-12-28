#!/usr/bin/env bash
# Downloads the APK built for the newest commit, signs it with the permanent key and checks it.
# The key lives outside this repo: $SIGNING_DIR/gospel-world.keystore and $SIGNING_DIR/.store_pass
# Usage: scripts/release-apk.sh <run-id> <output.apk>
set -euo pipefail
dir="${SIGNING_DIR:-$HOME/.gospel-world-signing}"; tmp="$(mktemp -d)"
gh run download "$1" -n gospel-world-apk -D "$tmp"
zipalign -f -p 4 "$tmp/app-release-signed.apk" "$tmp/aligned.apk"
apksigner sign --ks "$dir/gospel-world.keystore" --ks-key-alias gospelworld --ks-pass "file:$dir/.store_pass" --v4-signing-enabled false --out "$2" "$tmp/aligned.apk"
apksigner verify --print-certs "$2" 2>/dev/null | grep -i "55c0a32f3a56a9af86ca68855c271317383188bb78a38ffce2ce76eb1bf74a6e"
aapt dump badging "$2" | grep ^package
