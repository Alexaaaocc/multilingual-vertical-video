#!/bin/bash
# No package manager, network requests or setup in the skill directory.
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
if [ "$(uname -s)" != Darwin ] || ! xcrun -find swiftc >/dev/null 2>&1; then
  echo 'Use macOS with Xcode Command Line Tools (xcode-select --install).' >&2
  exit 2
fi
umask 077
cache="$(getconf DARWIN_USER_TEMP_DIR)multilingual-video-swift-v1"
mkdir -p "$cache"
sources=("$root"/Sources/*.swift "$root"/Templates/*.swift)
key="$( { xcrun swiftc --version 2>&1; cat "$root/render.sh" "${sources[@]}"; } | shasum -a 256 | cut -c1-24)"
binary="$cache/$key"
if [ ! -x "$binary" ]; then
  tmp="$(mktemp -d "$cache/tmp.XXXXXX")"
  trap 'rm -f "$tmp/renderer"; rmdir "$tmp"' EXIT
  xcrun swiftc -swift-version 5 -O -whole-module-optimization -suppress-warnings \
    -module-cache-path "$cache/modules" "${sources[@]}" -o "$tmp/renderer"
  mv "$tmp/renderer" "$binary"
  rmdir "$tmp"; trap - EXIT
fi
exec "$binary" --project "$root/examples/room" "$@"
