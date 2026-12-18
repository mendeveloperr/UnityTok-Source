#!/usr/bin/env bash
# UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
# Compiles the Claudetok tweak to an arm64 dylib (+ .deb) with Theos.
# Run (Linux / distrobox): bash $HOME/Claudetok/build/build.sh
set -euo pipefail
export THEOS="${THEOS:-$HOME/theos}"
SRC="$(cd "$(dirname "$0")/../src" && pwd)"
cd "$SRC"

KEY="${UNITYTOK_SIGN_KEY:-$HOME/.config/unitytok/release-signing.pem}"
if [ ! -f "$KEY" ]; then
  echo "Missing UnityTok signing key: $KEY" >&2
  exit 1
fi
openssl ec -in "$KEY" -pubout -conv_form uncompressed -outform DER |
  python3 -c 'import sys; from pathlib import Path
der = sys.stdin.buffer.read()
if len(der) != 91 or der[-65] != 4 or bytes.fromhex("06082a8648ce3d030107") not in der:
    sys.exit("Expected a P-256 release key")
Path("Features/Guard/UTReleaseKey.inc").write_text("static const uint8_t kCLDPub[65] = {" + ", ".join(hex(b) for b in der[-65:]) + "};\n")'
make clean >/dev/null 2>&1 || true
make FINALPACKAGE=1 "$@" 2>&1 | tail -25

bash "$SRC/../tools/sign-build.sh"

echo "--- artifacts ---"
find "$SRC/.theos/obj" -name '*.dylib' -exec sh -c 'echo "$1"; file "$1"' _ {} \;
find "$SRC/packages" -name '*.deb' 2>/dev/null -exec ls -la {} \; || true
