#!/usr/bin/env bash
# Fetch the Kirby's Return to Dream Land Deluxe dump from archive.org and unpack it into
# <out>/exefs + <out>/romfs, printing the pin numbers the port needs (module sizes, hashes,
# main build ID). Runs on a Linux runner: one pass, no retries of our own beyond curl's.
#
#   scripts/ci/fetch_kirby_dump.sh <out-dir>
#
# The archive holds a 7z with the game's NSP (or XCI). A Switch NSP is encrypted: hactool with a
# prod.keys extracts the ExeFS and RomFS. hactool is built from source (plain C, no libraries).
set -euo pipefail

OUT=${1:?usage: fetch_kirby_dump.sh <out-dir>}
ARC=${KIRBY_7Z_URL:-https://archive.org/download/01006-b-601380-e-000.-7z/%5B01006B601380E000%5D.7z}
WORK=${RUNNER_TEMP:-/tmp}/kirby-fetch
mkdir -p "$WORK" "$OUT"

# prod.keys candidates, tried in order (public repositories that ship prod.keys; only the console
# keys, no title keys, and none of the game's own data).
KEY_URLS=(
  https://raw.githubusercontent.com/THZoria/NX_Firmware/master/prod.keys
  https://raw.githubusercontent.com/AfterHrs/prodkeys/main/prod.keys
  https://raw.githubusercontent.com/Prodkeyspro/Prod-Keys/main/prod.keys
  https://raw.githubusercontent.com/sthetix/PROD.KEYS/main/prod.keys
)

echo "== fetch: $ARC"
# archive.org gives a few hundred KB/s per connection: parallel byte ranges (scripts/ci/dl.py).
if [ ! -f "$WORK/game.7z" ] || ! python3 -c "import sys,os; sys.exit(0 if os.path.getsize('$WORK/game.7z') == ${KIRBY_7Z_SIZE:-0} else 1)" 2>/dev/null; then
  python3 scripts/ci/dl.py "$ARC" "$WORK/game.7z" --threads "${KIRBY_DL_THREADS:-8}" || {
    echo "download failed; size on disk:"; ls -l "$WORK/game.7z" || true; exit 1; }
fi
ls -l "$WORK/game.7z"
sha256sum "$WORK/game.7z" || true

echo "== 7z listing"
7z l "$WORK/game.7z" | tail -12

echo "== extract"
mkdir -p "$WORK/x"
7z x -y -o"$WORK/x" "$WORK/game.7z" >/dev/null
rm -f "$WORK/game.7z"   # 5.4 GiB free as soon as the archive is open
ls -l "$WORK/x" | head -10

# One of these is in the archive: an .nsp, an .xci, or already-extracted exefs/romfs folders.
if [ -d "$WORK/x/exefs" ] || [ -d "$WORK/x/ExeFS" ]; then
  echo "== already extracted"
  src="$WORK/x"
else
  echo "== build hactool"
  rm -rf "$WORK/hactool"
  git clone --depth 1 https://github.com/SciresM/hactool "$WORK/hactool"
  (cd "$WORK/hactool" && cp config.mk.template config.mk && make -j"$(nproc)") || {
    echo "hactool did not build"; ls -l "$WORK/hactool" | head -20; exit 1; }
  ls -l "$WORK/hactool/hactool"

  # Pick the keyset that goes highest: a title made with firmware 15 needs its titlekek_0f, and
  # some prod.keys files stop at 12. All candidates are downloaded, the deepest one wins.
  keys=""; best=-1; i=0
  for u in "${KEY_URLS[@]}"; do
    i=$((i + 1)); f="$WORK/keys-$i.txt"
    if curl -fsSL --retry 2 -o "$f" "$u" && grep -q '^master_key_00' "$f"; then
      mk=$(grep -o '^master_key_[0-9a-fA-F]*' "$f" | sed 's/.*_//' | sort | tail -1)
      tk=$(grep -o '^titlekek_[0-9a-fA-F]*' "$f" | sed 's/.*_//' | sort | tail -1)
      echo "keys candidate $i: master_key_$mk titlekek_$tk ($(grep -c . "$f") lines) $u"
      v=$((16#$mk))
      if [ "$v" -gt "$best" ]; then best=$v; keys="$f"; fi
    fi
  done
  [ -n "$keys" ] || { echo 'no prod.keys could be downloaded'; exit 1; }
  echo "using keyset $keys (master_key up to $best)"

  # base first, then any update (its files win)
  mapfile -t packs < <(find "$WORK/x" -type f \( -iname '*.nsp' -o -iname '*.xci' \) -printf '%s\t%p\n' | sort -n | cut -f2-)
  echo "packs: ${packs[*]:-none}"
  [ "${#packs[@]}" -gt 0 ] || { echo 'no NSP/XCI in the archive'; exit 1; }

  for pk in "${packs[@]}"; do
    base=$(basename "$pk")
    out="$WORK/out/$base"
    mkdir -p "$out/pfs0"
    echo "== extract the NCAs from $base"
    # hactool has no "nsp" type: an NSP is a PFS0 container of NCAs + ticket. -t pfs0 unpacks them.
    case "${base,,}" in
      *.xci) t=xci ;;
      *)     t=pfs0 ;;
    esac
    set +e
    "$WORK/hactool/hactool" -t "$t" --outdir="$out/pfs0" "$pk" > "$WORK/pfs0-$base.log" 2>&1
    rc=$?
    set -e
    echo "hactool -t $t exit $rc"
    grep -aiE 'error|cannot|unknown|unsupported|invalid|missing|wrong|fail' "$WORK/pfs0-$base.log" | head -8 || true
    tail -6 "$WORK/pfs0-$base.log" || true
    ls -S "$out/pfs0" 2>/dev/null | head -6 || true
    rm -f "$pk"
  done

  # The Program NCA is the biggest one in the container: its ExeFS + RomFS are what the port builds from.
  prog=$(find "$WORK/out" -type f -name '*.nca' -printf '%s\t%p\n' | sort -n | tail -1 | cut -f2-)
  [ -n "$prog" ] || { echo 'no NCA came out of the container'; exit 1; }
  echo "== program NCA: $prog ($(stat -c%s "$prog") bytes)"
  # The NCA's sections are encrypted with the title key, which is in the ticket (the .tik in the container),
  # itself encrypted with titlekek_<keygen>: hactool takes that encrypted title key with --titlekey.
  tk=""
  tik=$(find "$WORK/out" -type f -name '*.tik' -size -4k | head -1)
  if [ -n "$tik" ]; then
    tk=$(python3 -c 'import sys; d=open(sys.argv[1],"rb").read(); print(d[0x180:0x190].hex())' "$tik")
    echo "ticket: $(basename "$tik") titlekey $tk"
  else
    echo "no .tik in the container"
  fi
  dest="$WORK/out/program"
  mkdir -p "$dest"
  set +e
  "$WORK/hactool/hactool" -t nca -x --suppresskeys --keyset="$keys" ${tk:+--titlekey="$tk"} \
    --exefsdir="$dest/exefs" --romfsdir="$dest/romfs" --section0dir="$dest/s0" --section1dir="$dest/s1" \
    "$prog" > "$WORK/hactool-program.log" 2>&1
  rc=$?
  set -e
  echo "hactool -t nca exit $rc"
  grep -av 'Failed to match key' "$WORK/hactool-program.log" | tail -50 || true
  ls "$dest" 2>/dev/null | head -5 || true

  # merge (base first, updates over it) -- in place: the runner's disk only ever holds one copy
  src="$dest"
fi

[ -d "$src/exefs" ] && [ -d "$src/romfs" ] || { echo "no exefs/romfs came out of the dump"; ls -la "$WORK/out" 2>/dev/null | head -10; exit 1; }

# case fixes: the port reads lowercase exefs / romfs
for a in exefs ExeFS; do [ -d "$src/$a" ] && [ "$a" != exefs ] && ln -sfn "$a" "$src/exefs"; done
for a in romfs RomFS; do [ -d "$src/$a" ] && [ "$a" != romfs ] && ln -sfn "$a" "$src/romfs"; done

rm -rf "$OUT/exefs" "$OUT/romfs"
mv "$src/exefs" "$OUT/exefs"
mv "$src/romfs" "$OUT/romfs"
echo "== dump ready in $OUT"
