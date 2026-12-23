#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRO_REPO="${1:-$ROOT/../arsiran-draw-pro}"

if [ ! -d "$PRO_REPO" ]; then
  echo "Private Pro repository not found: $PRO_REPO" >&2
  exit 1
fi
PRO_REPO="$(cd "$PRO_REPO" && pwd)"

mkdir -p "$ROOT/lib" "$ROOT/test"
ln -sfn "$PRO_REPO/lib" "$ROOT/lib/pro"

rm -rf "$ROOT/test/pro"
mkdir -p "$ROOT/test/pro"
cp "$PRO_REPO"/test/*.dart "$ROOT/test/pro/"

# Switch the public bridge from lib/pro_stub to the private overlay and hide
# the local edit from Git so the committed default stays false.
BRIDGE="$ROOT/lib/pro_bridge/pro_api.dart"
if [ ! -f "$BRIDGE" ]; then
  echo "Missing Pro bridge file: $BRIDGE" >&2
  exit 1
fi
tmp="$(mktemp)"
sed -e "s#export '../pro_stub/#export '../pro/#g" \
    -e 's/const bool arsiranProPackage = false;/const bool arsiranProPackage = true;/' \
    "$BRIDGE" > "$tmp"
mv "$tmp" "$BRIDGE"
if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git -C "$ROOT" update-index --skip-worktree -- lib/pro_bridge/pro_api.dart >/dev/null 2>&1 || true
fi

echo "Pro overlay ready from $PRO_REPO"
echo "  lib/pro  -> $PRO_REPO/lib"
echo "  test/pro <- $PRO_REPO/test (copied)"
echo "  lib/pro_bridge/pro_api.dart -> private Pro modules (local, skip-worktree)"
