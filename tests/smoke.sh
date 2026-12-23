#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$ROOT/health-check.sh"
[ -f "$SCRIPT" ]
sh -n "$SCRIPT"
sh "$SCRIPT" --help >/dev/null
OUT=$(sh "$SCRIPT" 2>&1 || true)
printf '%s\n' "$OUT" | grep 'MACHINE HEALTH CHECK' >/dev/null
printf '%s\n' "$OUT" | grep 'OVERALL RESULT' >/dev/null
echo "PASS: syntax, help and smoke checks"
