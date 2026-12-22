#!/bin/bash
# Vaadivaasal headless test runner. Usage: tools/run_tests.sh [test_name ...]
# Imports first (fresh clones lack .godot/global_script_class_cache.cfg, without
# which class_name types fail to parse), then runs each tests/*.gd with
# VV_NO_SAVE=1 and reports real exit codes. Exits non-zero if any test fails.
set -u
cd "$(dirname "$0")/.." || exit 2
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$GODOT" ]; then GODOT="$(command -v godot || true)"; fi
if [ -z "${GODOT}" ] || [ ! -x "$GODOT" ]; then echo "Godot binary not found (set GODOT=...)"; exit 2; fi

if [ ! -f .godot/global_script_class_cache.cfg ]; then
  timeout 600 "$GODOT" --headless --path . --import >/dev/null 2>&1
fi

# Helper scripts that are not standalone SceneTree tests.
SKIP=" bull_dummy "
# Capture/review harnesses: runnable, but not pass/fail gates by default.
HARNESS=" bull_review visual_playthrough perf_baseline "

if [ "$#" -gt 0 ]; then TESTS="$*"; else TESTS=$(ls tests/*.gd | xargs -n1 basename | sed 's/\.gd$//'); fi

pass=0; fail=0; failed=""
for name in $TESTS; do
  case "$SKIP" in *" $name "*) echo "SKIP $name (helper, not a test)"; continue;; esac
  if [ "$#" -eq 0 ]; then case "$HARNESS" in *" $name "*) echo "SKIP $name (capture harness; run explicitly)"; continue;; esac; fi
  log=$(mktemp)
  # Per-test env from each file's header (defaults that make it a real gate).
  extra_env=""; fps=120
  case "$name" in
    bull_pacing) extra_env="PROFILE=bold" ;;
    bull_ground|bull_turn_legs) extra_env="SEED=7" ;;
    moves) extra_env="MODE=${MODE:-toss}" ;;
    rig_bull|rig_player) fps=60 ;;
    rig_catch) extra_env="SIDE=${SIDE:-1}"; fps=30 ;;
    grip) extra_env="SIDE=${SIDE:-1}"; fps=30 ;;
    bull_spin|bull_strikes) fps=30 ;;
    full_loop) extra_env="VV_SAVE_PATH=/tmp/vv-test-loop.json VV_NO_SAVE=" ;;
    save_persistence) extra_env="VV_SAVE_PATH=/tmp/vv-test-save.json VV_NO_SAVE=" ;;
  esac
  env VV_NO_SAVE=1 $extra_env timeout "${TEST_LIMIT:-100}" "$GODOT" --headless --fixed-fps $fps --path . --script "res://tests/$name.gd" >"$log" 2>&1
  ec=$?
  # Godot exits 0 when a script does not parse. That is not a pass, in the test or in the game code.
  if grep -qE "Failed to load script \"res://|SCRIPT ERROR: (Parse|Compile) Error" "$log"; then ec=98; fi
  if [ $ec -eq 0 ]; then echo "PASS $name"; pass=$((pass+1));
  else echo "FAIL $name (exit $ec)"; grep -E "FAIL|SCRIPT ERROR|ERROR" "$log" | head -5; fail=$((fail+1)); failed="$failed $name"; fi
  rm -f "$log"
done
echo "----"
echo "passed=$pass failed=$fail${failed:+  failed tests:$failed}"
[ $fail -eq 0 ]
