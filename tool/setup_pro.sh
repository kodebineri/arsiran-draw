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

echo "Pro overlay ready from $PRO_REPO"
echo "  lib/pro  -> $PRO_REPO/lib"
echo "  test/pro <- $PRO_REPO/test (copied)"
