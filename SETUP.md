# Kirby's Return to Dream Land Deluxe on your PC — the beginner's guide

Everything from nothing to pressing Play. No terminal, no coding, no previous setup. Every step says how long it
takes, so you always know where you are.

**What this program is:** it runs *Kirby's Return to Dream Land Deluxe* (the Nintendo Switch game) as a normal
Windows program, built from your own game files. It contains **no game data** — the game's own files come from you.

---

## What you need first

| | |
|---|---|
| Windows | 10 or 11, 64-bit |
| CPU | any modern Intel / AMD with AVX2 (Ryzen 5 / i5 of the last 10 years are fine) |
| Graphics | a Vulkan 1.3 graphics card (any AMD, NVIDIA or recent Intel GPU) |
| Free disk space | about 15 GB (the game files + the built game code) |
| Network | for the downloads below |

**Total time, fast connection (100 Mbps): about 20 minutes**, of which ~10 minutes is the download and ~10 minutes
the one-time build. **On a slower connection (20 Mbps): about 1 hour**, mostly waiting for the download.

---

## Step 1 — Download the program (1 minute, 81 MB)

1. Open **https://github.com/Coolsbiii/kirbys-return-to-dream-land-pc/releases/tag/latest**
2. Download **`kirby-rtdl-pc-setup-v1.0.4.zip`** (80.8 MB).
3. Right-click the file → **Extract All…** → make a folder like **`C:\KirbyPC`**.
   **Not** inside `Program Files` — the program keeps saves and settings next to itself and needs a folder it can
   write to.

You now have in `C:\KirbyPC`: `lasrecomp.exe`, `Play.bat`, `zig\`, `gamelib-src\`, `SETUP.md`, `README.md`.

---

## Step 2 — Get the game files (8 to 40 minutes, 5.35 GB)

The program needs the game's own folder — the one holding **`exefs`** and **`romfs`**. Take it already extracted
from the release below (easy), or build it from your own NSP with hactool (advanced, at the bottom).

1. Open **https://github.com/Coolsbiii/kirbys-return-to-dream-land-pc/releases/tag/kirby-dump**
2. Download these three files (about 1.8 GB each, 5.35 GB in total):
   - `dump-part-00.zip`
   - `dump-part-01.zip`
   - `dump-part-02.zip`
3. Make a folder **`C:\KirbyPC\game`**.
4. With **7-Zip** (free, 7-zip.org — Windows' own unzip works too, but 7-Zip unpacks all three into one folder
   more comfortably): right-click `dump-part-00.zip` → **7-Zip → Extract Here** into `C:\KirbyPC\game`.
   Do the same for `dump-part-01.zip` and `dump-part-02.zip` into the **same** folder — they hold different files
   and merge into one tree. Say **Yes** when Windows asks to merge folders.

**Time:** the download is the long part — 100 Mbps ≈ 8 minutes, 20 Mbps ≈ 40 minutes. The unpacking copies
5.35 GB (they are stored zips, no real decompression): about 3 minutes on an SSD, 8 on a hard drive.

When it is done, `C:\KirbyPC\game` must look like this:

```
C:\KirbyPC\game\
   exefs\
     main
     main.npdm
     sdk
     subsdk0
     rtld
   romfs\
     (6,084 files: a lot of folders)
```

**Check:** `exefs` and `romfs` are the **only** two folders at the top of `game`. If you see
`game\exefs\...` AND `game\game\exefs\...`, the parts were unzipped into different places — move the files so
there is one `exefs` and one `romfs` at `C:\KirbyPC\game`.

---

## Step 3 — Start it and point it at the folder (1 minute)

1. Double-click **`Play.bat`** in `C:\KirbyPC` (or `lasrecomp.exe`). A small window opens: the start screen.
2. Press **Game folder** and choose **`C:\KirbyPC\game`**.
3. The start screen now says the game files are ready and that the game code is not built yet.

---

## Step 4 — The one-time build (10 to 30 minutes, once)

Press **Play**. The first time, the program translates the game's own code into C and compiles it with the bundled
compiler:

- the start screen shows a **progress bar with the percentage**; that is the build;
- **how long:** on a Ryzen 9 7900 about 10 minutes; on a 4-core laptop about 30; it happens **once**;
- you can leave it running — the bar keeps moving. Don't close the window; if you do, the next start carries on
  from what is already built.

Afterwards the game code lives in `C:\KirbyPC\game\lasgame.dll` and every later start skips the build.

---

## Step 5 — Play

The game starts on its own after the build, or press **Play** on the start screen.

**Controls (keyboard):**

| Switch | Key |
|---|---|
| A / B / X / Y | K / J / L / I |
| L / R | Q / E |
| ZL / ZR | 1 / 3 |
| + / − | Enter / Backspace |
| Move | W A S D |
| D-pad | Arrow keys |

**Expected so far:** the game runs; it stops in the middle of the game's own startup code (inside the switch's
`printf` routines) while an address in the middle of a function is called — the port is not at the title screen
yet. The last run's story is in `lasrecomp.log` next to the exe; full detail in `docs/kirby-plan.md` on the
repository's Code page.

---

## Where everything lives

| What | Where |
|---|---|
| The program | `C:\KirbyPC\lasrecomp.exe` |
| Saves | `C:\KirbyPC\save\` (a backup is made at every launch) |
| Settings | `C:\KirbyPC\larecomp.ini` |
| The log of the last run | `C:\KirbyPC\lasrecomp.log` (earlier runs: `lasrecomp-backup-*.log`) |
| Controls and keys | in game: **F1** menu → Controls tab |

---

## If something goes wrong

| What you see | What it means | What to do |
|---|---|---|
| "No Kirby's Return to Dream Land Deluxe game files here" | the folder you picked isn't the one with `exefs` + `romfs` | pick `C:\KirbyPC\game`, the folder that *contains* `exefs` and `romfs` |
| "This copy is another version of the game (build ID …)" | another dump (another region or update) | use the `kirby-dump` files above |
| The build bar doesn't move for a long time | the compiler is on a very large file | leave it; a slow laptop takes up to 30 minutes |
| It stops with "no function at …" | the port stopped on a call it doesn't know yet | that is the current state of the port, see above |
| Sound, video, picture size | — | **F1** menu on the start screen and in game |

---

## The whole thing at a glance

| Step | What | Time |
|---|---|---|
| 1 | download + unzip the program (81 MB) | 1 minute |
| 2 | download the 3 game-file parts (5.35 GB) | 8 min at 100 Mbps, 40 min at 20 Mbps |
| 2b | unpack them into `C:\KirbyPC\game` | 3 to 8 minutes |
| 3 | run `Play.bat`, pick the folder | 1 minute |
| 4 | first-launch build of the game code | 10 to 30 minutes, once |
| 5 | Play | — |

---

## Advanced: building the game files from your own NSP

The same files the release carries, made from your own copy of the game. Linux or macOS with the usual tools:

1. Take your own copy of the game as an NSP (title id `01006B601380E000`, version 1.0.0).
2. Put a `prod.keys` beside it (one that reaches key generation 15 — for example the THZoria `NX_Firmware` one).
3. `scripts/ci/fetch_kirby_dump.sh <out folder>` in this repository does the whole job: it downloads the archive,
   unpacks the 7z, runs `hactool -t pfs0` for the container, reads the ticket's title key, runs `hactool -t nca`
   for the ExeFS and RomFS, and writes `out/exefs` + `out/romfs`.
4. Point the program's **Game folder** at `out`.

Everything that process learned about this game — module sizes, build IDs, function counts — is in
[`docs/kirby-plan.md`](docs/kirby-plan.md), and the pin numbers are in `tools/data/kirby-pins.json`.
