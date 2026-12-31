#!/usr/bin/env bash
# Kirby's Return to Dream Land Deluxe play test: power-on to a stage from a fresh profile.
#
#   scripts/playtest/playtest.sh <game dir> <out dir>
#
# Runs the built app headless (Xvfb + lavapipe on a CI runner, the desktop's own GPU with a display
# on a PC) with a scratch profile and save folder, drives it with the scripted input in
# PLAYTEST_INPUT (frame:BUTTON:length, see docs/debug-hooks.md), takes shots at PLAYTEST_SHOTS and
# writes report.txt with the version line, the shots and the frame rate.
set -uo pipefail

GAME=${1:-extracted}
OUT=${2:-build/playtest}
EXE=${EXE:-build/lasrecomp}
SECS=${PLAYTEST_SECS:-1200}
SHOTS=${PLAYTEST_SHOTS:-1200,2400,3600}
INPUT=${PLAYTEST_INPUT:-"300:A:6,520:A:6,900:A:6,1300:A:6,1900:A:6,2600:A:6,3400:A:6,4300:A:6,5400:A:6"}
LAST=${PLAYTEST_LAST_FRAME:-${SHOTS##*,}}

mkdir -p "$OUT" build/testdata build/testsave
rm -f "$OUT"/*.png "$OUT/run.log"

export LARECOMP_NO_AUDIO=1 LARECOMP_NO_MOVIE_AUDIO=1 LARECOMP_NO_UPDATE_CHECK=1
export LARECOMP_DATA_ROOT="$PWD/build/testdata" LARECOMP_SAVE_DIR="$PWD/build/testsave"
export LARECOMP_SHOT_PATH="$PWD/$OUT/final.png" LARECOMP_WINDOW_SHOT="$LAST" LARECOMP_EXIT_AFTER_SHOT=1
export LARECOMP_SHOTS="$SHOTS"

if [ -n "${PLAYTEST_XVFB:-}" ]; then
  timeout -k 10 "${SECS}s" xvfb-run -a -s "-screen 0 1280x720x24" "$EXE" "$GAME" > "$OUT/run.log" 2>&1
else
  timeout -k 10 "${SECS}s" "$EXE" "$GAME" > "$OUT/run.log" 2>&1
fi
rc=$?
echo "exit=$rc" > "$OUT/status.txt"

# Every shot the run took, renamed by frame, and a report line each.
for f in build/shots_*.png "$OUT/final.png"; do
  [ -f "$f" ] || continue
  b=$(basename "$f")
  [ "$f" = "$OUT/final.png" ] || cp -f "$f" "$OUT/$b"
done

{
  echo "Kirby's Return to Dream Land Deluxe play test"
  echo "commit: ${GITHUB_SHA:-local}"
  echo "game dir: $GAME"
  echo "exit: $rc"
  grep -aE '\[game\] version|\[gamelib\]|^loaded |^relocated|FATAL|\*\*\* ' "$OUT/run.log" | head -30
  echo "-- shots"
  ls -1 "$OUT"/*.png 2>/dev/null || echo "(no shots)"
  echo "-- frame rate"
  grep -aoE '[0-9.]+ fps' "$OUT/run.log" | awk '{s+=$1; n++; if (n==1 || $1<mn) mn=$1; if ($1>mx) mx=$1}
    END { if (n) printf "fps: avg %.1f, min %.1f, max %.1f (%d samples)\n", s/n, mn, mx, n; else print "fps: none logged" }'
  echo "-- last lines"
  tail -20 "$OUT/run.log"
} > "$OUT/report.txt"

cat "$OUT/report.txt"
exit 0
