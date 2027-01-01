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
  `dbc4fefe54a27b48ee4887eefacb0d02e0f4ea3f`). Inside: `[01006B601380E000][1.0.0][0][15.0.1].nsp` (5,368,053,696
  bytes, the base game, no update) and a PNG.
* `.github/workflows/dump.yml` + `scripts/ci/fetch_kirby_dump.sh`: downloads it once in parallel byte ranges
  (`scripts/ci/dl.py`; archive.org serves ~250 KB/s per connection), unpacks the 7z, unpacks the NSP container
  (`hactool -t pfs0`; hactool has no `nsp` type), then decrypts the Program NCA (`hactool -t nca` with the ticket's
  title key, and a `prod.keys` that reaches key generation 15 — the THZoria set; the AfterHrs one stops at 12 and the
  sections fail their hashes). The ExeFS + RomFS are packed as stored zip parts on the `kirby-dump` release and
  `scripts/ci/zip_dump.py` unpacks them again.
* `scripts/ci/census.py` writes the pin numbers to `tools/data/kirby-pins.json` (also `census.md` on the release).

## Census (1.0.0, firmware 15.0.1)

| exefs module | size | build ID |
|---|---|---|
| main | 11,923,913 | `FA24EA3C3A512C072A2062556C9C9692B3E6ACE1` |
| main.npdm | 1,572 | — |
| rtld | 7,132 | `567CDD4C5251494C5CD70822E3CCC740C190C2B2` |
| sdk | 5,991,244 | `3644A6760469451CABC99F00C540ACC2A64AEE41` |
| subsdk0 | 3,385,425 | `D0F13015E5BADF2243D60A2BC9B978DDDBA80608` |

RomFS: 6,084 files, 5,333,752,725 bytes (4.97 GiB). The generator lifts 65,538 main, 45,923 sdk and 17,807 subsdk0
functions.

## What the first boots found

1. *The randomizer's code variants are Link's Awakening's* — `tools/rando/patch_variants.json` holds LAS instruction
   words at LAS offsets; at Kirby's offsets they lifted into branches to addresses that do not exist
   (`f_70007e1dd0`, undefined at load). The generator now loads them only for the Zelda version keys.
2. `nn::init::Start` was not found by its exact mangled name; the boot looks it up by symbol, then by substring.
3. sdk's `vfprintf` calls an address inside itself (`0x700457c59c`) through a register, so no branch named it and
   `rt_dispatch` found no function there. The generator now treats every aligned 64-bit word of the module's image
   that lands in its text as a function start (literal pools sit inside the text), and two more such addresses are
   pinned as hints by build ID (`k_fn_hints[]` in `runtime/gen/module.cpp`).
4. A `br` through a loaded pointer table can land between two function starts. `rt_dispatch` now falls back to the
   function that holds the address, and only enters it at an interior label when that function was generated with
   the all-labels switch (`<name>_fn_all[]`, next to `<name>_fn_addrs[]`/`_fn_ptrs[]`; `GAMELIB_ABI 3`). Functions
   without the switch re-ran from their entry and recursed to death (`a31830f`), hence the per-function flag.
   The entry check reads `c->pc`, so every direct call (`bl` to a known function) and tail branch (`b`) now sets
   `c->pc = target` before the call — a stale `c->pc` sent a normally called function into its own switch and
   recursed (host stack overflow in `f_70045c4250`, from `nn::init::Start+0x2c`).
5. Past that, sdk's init arrays (112) and subsdk0's (45) run, then `nn::lm::Initialize` asks `sm:` for the `lm`
   service. `sm:` is a TIPC interface since firmware 12.0.0 (the command id is the low 16 bits of Header0Tag, 16+,
   raw data right after the 8-byte header with no SFCI header and no 16-byte alignment), and the runtime's IPC
   layer only spoke CMIF. `runtime/ipc.c` now parses TIPC requests and writes TIPC replies (tag echoed, handles,
   result word, out data), and `sm:` handles TIPC RegisterClient (16), GetServiceHandle (17), RegisterService (18)
   and UnregisterService (19).

6. `nnMain` calls `nnMain+0xd8` through `x10` (`blr`, not a `bl`, so nothing named it as a function start). It is
   pinned as a generator hint by main's build ID (`k_fn_hints[]`), and the ADRP+ADD address scan's window grew
   from 8 to 24 instructions so a code address materialized further from its page load is caught too.
7. `apm::SetPerformanceConfiguration` calls `apm::CheckPerformanceList+0xae` the same way (sdk); pinned too, and
   the ADRP+ADD scan now also reads the LSL #12 shift of the add.
8. `oe::SetFocusHandlingMode` calls its own `+0x5c` the same way; pinned, and the missing-function FATAL now logs
   the caller's instructions around the call so the addressing mode is on record if it happens again.

## The modules

`exefs` holds `main`, `main.npdm`, `rtld`, `sdk` and `subsdk0`. The runtime loads `main` (`0x7000000000`),
`sdk` (`0x7004000000`) and `subsdk0` (`0x7008000000`) and lifts their functions; `rtld` (7 KB, the dynamic
linker) is not loaded or recompiled — nothing in this title has called into it so far.

## Status

The Linux CI lane builds the app, generates the game code from the dump and boots it headless (Xvfb + lavapipe)
through `scripts/playtest/playtest.sh`, which drives the scripted input, takes a filmstrip of shots and writes
`report.txt` (version line, shots, frame rate, last lines) to the `playtest` release. The Windows lane publishes
`kirby-rtdl-pc-setup-<version>.zip` (the app + LGPL FFmpeg + zig, plus `Play.bat` / `Setup.bat` / `KirbySetup.ps1`
and `SETUP.md` from `tools/`; no game data) on the `latest` release.

A shot of the game's own title screen is still the next milestone — see the playtest release's `report.txt` for
the last stop.
