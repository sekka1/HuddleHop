#!/usr/bin/env bash
# End-to-end test: launches the real game in LÖVE with --selftest. The game
# plays every level with bot players (2 to 8 of them), drives the menus with
# simulated key presses, checks saving, then renders every screen and saves a
# screenshot of each. It exits non-zero if any check fails.
#
# Needs LÖVE 11.5 on PATH. With no display (CI), it uses xvfb-run.
# Screenshots are copied to $E2E_SHOTS_DIR (default: tests/e2e/screenshots).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SHOTS_DIR="${E2E_SHOTS_DIR:-$ROOT/tests/e2e/screenshots}"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

# No sound card needed.
export SDL_AUDIODRIVER=dummy
export ALSOFT_DRIVERS=null

SAVE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/love/huddle_hop"
rm -f "$SAVE_DIR"/shot_*.png

run=(love "$ROOT/src" --selftest)
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
  run=(xvfb-run -a -s "-screen 0 1280x720x24" "${run[@]}")
fi

set +e
timeout 600 "${run[@]}" >"$LOG" 2>&1
status=$?
set -e

grep -E '^(PASS|FAIL|SELFTEST)' "$LOG" || true
if grep -q '^FAIL' "$LOG"; then
  echo "E2E: some checks failed (see FAIL lines above)" >&2
fi
if [ "$status" -ne 0 ] || ! grep -qE '^SELFTEST: [0-9]+ checks, 0 failures' "$LOG"; then
  echo "E2E: failed (exit code $status). Full game output:" >&2
  cat "$LOG" >&2
  exit 1
fi

mkdir -p "$SHOTS_DIR"
shots=("$SAVE_DIR"/shot_*.png)
if [ ! -e "${shots[0]}" ]; then
  echo "E2E: the game passed its checks but saved no screenshots" >&2
  exit 1
fi
cp "${shots[@]}" "$SHOTS_DIR"/
echo "E2E: passed. ${#shots[@]} screenshots in $SHOTS_DIR"
