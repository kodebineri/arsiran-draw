#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ ! -f "$ROOT/.env.example" ]]; then
  echo "Missing $ROOT/.env.example" >&2
  exit 1
fi
if [[ -f "$ROOT/.env" ]]; then
  echo ".env already exists; leaving it unchanged."
  exit 0
fi
cp "$ROOT/.env.example" "$ROOT/.env"
echo "Created .env from .env.example. Fill in your RevenueCat and Google Drive client IDs."
