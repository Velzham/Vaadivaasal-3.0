#!/bin/bash
# Vaadivaasal headless test runner. Usage: tools/run_tests.sh [test_name ...]
# Imports first (fresh clones lack .godot/global_script_class_cache.cfg, without
# which class_name types fail to parse), then runs tests/*.gd side by side with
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
SKIP=" bull_dummy leap_lib "
# Capture/review harnesses: runnable, but not pass/fail gates by default.
HARNESS=" bull_review visual_playthrough perf_baseline "

if [ "$#" -gt 0 ]; then TESTS="$*"; else TESTS=$(ls tests/*.gd | xargs -n1 basename | sed 's/\.gd$//'); fi

# JOBS tests run side by side (default 3). Each test has its own save file, so they do not depend on each other.
# A script that does not compile stops its test at once instead of waiting for the time limit.
JOBS="${JOBS:-3}"
OUT=$(mktemp -d)
run_one() {
  t0=$SECONDS; name=$1; log="$OUT/$name.log"
  # Per-test env from each file's header (defaults that make it a real gate).
  extra_env=""; fps=120; file=$name
  case "$name" in
    bull_pacing) extra_env="PROFILE=bold SEED=${SEED:-3}" ;;
    bull_pacing:*) file=bull_pacing; extra_env="PROFILE=${name#*:} SEED=${SEED:-3}" ;;
    grip:*|rig_catch:*) file=${name%%:*}; extra_env="SIDE=${name#*:}"; fps=30 ;;
    bull_ground|bull_turn_legs) extra_env="SEED=7" ;;
    arena_rig) fps=60 ;;
    bull_motion_lab) mkdir -p "$OUT/home"; extra_env="HOME=$OUT/home" ;;
    moves) extra_env="MODE=${MODE:-toss}" ;;
    rig_bull|rig_player|leap|rage) fps=60 ;;
    rig_catch) extra_env="SIDE=${SIDE:-1}"; fps=30 ;;
    grip) extra_env="SIDE=${SIDE:-1}"; fps=30 ;;
    bull_spin|bull_strikes) fps=30 ;;
    full_loop:*) file=full_loop; extra_env="STAGE=${name#*:} VV_SAVE_PATH=/tmp/vv-test-loop-${name#*:}.json VV_NO_SAVE=" ;;
    full_loop) extra_env="VV_SAVE_PATH=/tmp/vv-test-loop.json VV_NO_SAVE=" ;;
    gameplay_*) extra_env="VV_SAVE_PATH=/tmp/vv-test-$name.json VV_NO_SAVE=" ;;
    save_persistence) extra_env="VV_SAVE_PATH=/tmp/vv-test-save.json VV_NO_SAVE=" ;;
  esac
  env VV_NO_SAVE=1 VV_SAVE_PATH=/tmp/vv-test-none.json $extra_env timeout "${TEST_LIMIT:-100}" "$GODOT" --headless --fixed-fps $fps --path . --script "res://tests/$file.gd" >"$log" 2>&1 &
  pid=$!
  bad="Failed to load script \"res://|SCRIPT ERROR: (Parse|Compile) Error"
  while kill -0 $pid 2>/dev/null; do
    if grep -qE "$bad" "$log"; then sleep 1; kill $pid 2>/dev/null; break; fi
    sleep 0.5
  done
  wait $pid; ec=$?
  # Godot exits 0 when a script does not parse. That is not a pass, in the test or in the game code.
  if grep -qE "$bad" "$log"; then ec=98; fi
  # A script error ends a test function early, so the checks after it never ran.
  case "$name" in gameplay_*|full_loop*|revamp_screens) if grep -q "SCRIPT ERROR" "$log"; then ec=97; fi ;; esac
  if [ $ec -eq 0 ]; then echo "PASS $name ($((SECONDS-t0)) s)" | tee "$OUT/$name.pass"
  else { echo "FAIL $name (exit $ec)"; grep -E "FAIL|SCRIPT ERROR|ERROR" "$log" | grep -v "blend shape track" | head -8; grep -A2 -E "SCRIPT ERROR" "$log" | grep "at:" | sort -u | head -5; } | tee "$OUT/$name.fail"; fi
}
for name in $TESTS; do
  case "$SKIP" in *" $name "*) echo "SKIP $name (helper, not a test)"; continue;; esac
  if [ "$#" -eq 0 ]; then case "$HARNESS" in *" $name "*) echo "SKIP $name (capture harness; run explicitly)"; continue;; esac; fi
  while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 0.3; done
  run_one "$name" &
done
wait
pass=$(ls "$OUT" | grep -c "\.pass$"); fail=$(ls "$OUT" | grep -c "\.fail$")
echo "----"
echo "passed=$pass failed=$fail   logs: $OUT"
[ "$fail" -eq 0 ]
