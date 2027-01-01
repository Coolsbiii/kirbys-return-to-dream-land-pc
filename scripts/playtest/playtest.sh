#!/usr/bin/env bash
# Kirby's Return to Dream Land Deluxe play test: power-on to a stage from a fresh profile.
#
#   scripts/playtest/playtest.sh <game dir> <out dir>
#
# Runs the built app headless (Xvfb + lavapipe on a CI runner, the desktop's own GPU with a display
# on a PC) with a scratch profile and save folder, drives it with the scripted input in
# PLAYTEST_INPUT (frame:BUTTON:length, see docs/debug-hooks.md), takes a filmstrip at PLAYTEST_SHOTS,
# a window shot at PLAYTEST_LAST_FRAME, and writes report.txt with the version line, the shots, the
# frame rate and the last lines of the log. A FATAL or a crash in the log ends the run at once.
set -uo pipefail

GAME=${1:-extracted}
OUT=${2:-build/playtest}
EXE=${EXE:-build/lasrecomp}
SECS=${PLAYTEST_SECS:-1200}
SHOTS=${PLAYTEST_SHOTS:-600,1200,1800,2400,3000,3600}
INPUT=${PLAYTEST_INPUT:-"300:A:6,520:A:6,900:A:6,1300:A:6,1900:A:6,2600:A:6,3400:A:6,4300:A:6,5400:A:6"}
LAST=${PLAYTEST_LAST_FRAME:-${SHOTS##*,}}
LOG=build/testdata/lasrecomp.log

mkdir -p "$OUT" build/testdata build/testsave
rm -f "$OUT"/*.png "$OUT/run.log" build/shots_*.png "$LOG"

export LARECOMP_NO_AUDIO=1 LARECOMP_NO_MOVIE_AUDIO=1 LARECOMP_NO_UPDATE_CHECK=1 LARECOMP_HIDDEN=1
export LARECOMP_NO_LAUNCHER=1
export LARECOMP_DATA_ROOT="$PWD/build/testdata" LARECOMP_SAVE_DIR="$PWD/build/testsave"
export LARECOMP_INPUT="$INPUT" LARECOMP_SHOTS="$SHOTS" SHOT_ID=kirby
export LARECOMP_SHOT_PATH="$PWD/$OUT/final.png" LARECOMP_WINDOW_SHOT="$LAST" LARECOMP_EXIT_AFTER_SHOT=1

run_game() {
  if [ -n "${PLAYTEST_XVFB:-}" ] || [ -z "${DISPLAY:-}" ]; then
    xvfb-run -a -s "-screen 0 1280x720x24" "$EXE" "$GAME"
  else
    "$EXE" "$GAME"
  fi
}

run_game > "$OUT/run.log" 2>&1 &
pid=$!
# a FATAL (or a crash line) ends it: 20 s for the app's own crash dump to finish, then the timeout goes
for i in $(seq 1 "$SECS"); do
  kill -0 "$pid" 2>/dev/null || break
  if [ -f "$LOG" ] && grep -qaE 'FATAL|\*\*\* ' "$LOG"; then
    for j in $(seq 1 20); do kill -0 "$pid" 2>/dev/null || break 2; sleep 1; done
    kill "$pid" 2>/dev/null; break
  fi
  sleep 1
done
wait "$pid"
rc=$?
echo "exit=$rc" > "$OUT/status.txt"
# the app writes its own log into the data folder (runtime/paths.c): the version line, the crash, the fps lines
cp -f "$LOG" "$OUT/game.log" 2>/dev/null || true
[ -f "$OUT/game.log" ] || cp -f "$OUT/run.log" "$OUT/game.log" 2>/dev/null || : > "$OUT/game.log"

# Every shot the run took, renamed by frame.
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
  echo "-- input"
  echo "$INPUT"
  echo "-- log"
  grep -aE '\[game\] version|\[gamelib\]|^loaded |^relocated|FATAL|\*\*\* |\[hle\] UNIMPLEMENTED|\[ipc\]' "$OUT/game.log" | head -40 || true
  echo "-- shots"
  ls -1 "$OUT"/*.png 2>/dev/null || echo "(no shots)"
  echo "-- frame rate"
  grep -aoE '[0-9.]+ fps' "$OUT/game.log" | awk '{s+=$1; n++; if (n==1 || $1<mn) mn=$1; if ($1>mx) mx=$1}
    END { if (n) printf "fps: avg %.1f, min %.1f, max %.1f (%d samples)\n", s/n, mn, mx, n; else print "fps: none logged" }'
  echo "-- last lines"
  tail -40 "$OUT/game.log"
} > "$OUT/report.txt"

cat "$OUT/report.txt"
exit 0
