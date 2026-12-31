# Kirby's Return to Dream Land Deluxe on PC — the plan

A native Windows/Linux port of *Kirby's Return to Dream Land Deluxe* (Nintendo Switch, HAL Laboratory,
2023-02-24, title `01006B601380E000`, application `70010000058797`) on the static-recompilation stack of
[LAS Recomp](https://github.com/peiikai/LASRecomp) and its Kirby fork
[Dreamstar Recomp](https://github.com/pixelnorth/DreamstarRecomp) (both MIT).

**No game code and no game files ship here.** The player's own extracted game files (`exefs/` + `romfs/`) are
recompiled on the player's machine; the generated C is never committed.

## What was retargeted

Dreamstar Recomp recompiles *Kirby Star Allies* (`01006BB00C6F0000`). This fork points the same stack at Return
to Dream Land Deluxe:

| where | what changed |
|---|---|
| `runtime/game_addresses/versions.h` | a `rtdl_1_0_0` entry with this game's `exefs/main` build ID |
| `runtime/game_addresses.c` | an empty address table for it; `kirby_addrs()` returns 0/0 (Star Allies' frame-step table and camera aspect float are that game's own); the title id (`GetInfo` 18) and the add-on base are this game's |
| `runtime/game_addresses.h` | `game_is_kirby()` covers both Kirby titles (the Zelda features and their `GA()` addresses stay off), plus `game_is_rtdl()` and `game_key_is_kirby()` |
| `runtime/gen/game_addresses.cpp` | `rtdl_*` versions select the empty patch-address table |
| `runtime/gen/patches.cpp` | `rtdl_*` generates no patches yet (Star Allies' patch sites are that game's instructions) |
| `runtime/nvn/pace.c`, `runtime/hle/widescreen.c` | the Star Allies frame-step table and aspect float are skipped when 0 |
| `runtime/ui/launcher.mm` | the Kirby start screen accepts either Kirby title |

## The dump

* archive.org item `01006-b-601380-e-000.-7z`, file `[01006B601380E000].7z` (5,368,962,559 bytes, SHA-1
  `dbc4fefe54a27b48ee4887eefacb0d02e0f4ea3f`).
* `.github/workflows/dump.yml` + `scripts/ci/fetch_kirby_dump.sh`: downloads it once, opens the 7z, decrypts the
  NSP with hactool and a public `prod.keys`, and packs the extracted `exefs/` + `romfs/` into stored zip parts
  (under GitHub's 2 GiB asset cap) on the `kirby-dump` release. `scripts/ci/zip_dump.py` unpacks them again.
* `scripts/ci/census.py` writes the pin numbers to `tools/data/kirby-pins.json`: every ExeFS module's size and
  SHA-256 and the main program's build ID.

## Status

Gate 0 (census) is waiting on the archive.org download; see the `kirby-dump` release's `census.md` and
`tools/data/kirby-pins.json` once it lands.
