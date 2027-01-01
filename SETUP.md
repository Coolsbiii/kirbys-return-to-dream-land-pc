# Kirby's Return to Dream Land Deluxe on your PC — the beginner's guide

Everything from nothing to pressing Play. No terminal, no coding, no previous setup. Every step says how long it
takes, so you always know where you are.

**What this program is:** it runs *Kirby's Return to Dream Land Deluxe* (the Nintendo Switch game) as a normal
Windows program, built from your own game files. It contains **no game data** — the game's own files come from you.

---

## The 30-second version

1. Unzip the setup zip into `C:\KirbyPC` (not Program Files).
2. Double-click **`Play.bat`**.
3. Press **Set it up** in the window that opens. It downloads the game files and builds the game by itself,
   with a progress bar and the minutes left under it.
4. Press **Play** when it says Ready.

That is the whole thing. Everything below explains what each step does and what to do if anything looks wrong.

---

## What you need first

| | |
|---|---|
| Windows | 10 or 11, 64-bit |
| CPU | any modern Intel / AMD with AVX2 (Ryzen 5 / i5 of the last 10 years are fine) |
| Graphics | a Vulkan 1.3 graphics card (any AMD, NVIDIA or recent Intel GPU) |
| Free disk space | about 14 GB (the game files, their working copy and the built game code) |
| Network | for the downloads |

**Total time, fast connection (100 Mbps): about 20 minutes**, of which ~10 minutes is the download and ~10 minutes
the one-time build. **On a slower connection (20 Mbps): about 1 hour**, mostly waiting for the download.

---

## Step 1 — Download the program (1 minute, 81 MB)

1. Open **https://github.com/Coolsbiii/kirbys-return-to-dream-land-pc/releases/tag/latest**
2. Download **`kirby-rtdl-pc-setup-v1.0.4.zip`** (80.8 MB).
3. Right-click the file → **Extract All…** → make a folder like **`C:\KirbyPC`**.
   **Not** inside `Program Files` — the program keeps saves and settings next to itself and needs a folder it can
   write to.

You now have in `C:\KirbyPC`: `lasrecomp.exe`, **`Play.bat`**, **`Setup.bat`**, `KirbySetup.ps1`, `zig\`,
`gamelib-src\`, `SETUP.md`, `README.md`.

---

## Step 2 — Double-click `Play.bat` (the window does the rest)

The window is the whole setup, with the game's own key art and cover beside it. Its **CONTROLS**
page lists the keyboard keys and shows the official Xbox, PlayStation and Switch controller pictures.
What it does, in order, with the bar moving for each:

| It shows | What it is doing | How long |
|---|---|---|
| "Check your PC" | free disk space, the program's own files | a second |
| "Downloading part 1, 2, 3 of 3" | the three game-file downloads (1.8 GB each, 5.35 GB in all) — resumable, the line under the bar shows MB/s and the minutes left | 8 min at 100 Mbps, 40 at 20 Mbps |
| "Unpacking part 1, 2, 3 of 3" | copies the game files into **`C:\KirbyPC\game`** (`exefs` + `romfs`) | 3 min on an SSD |
| "Building the game code (once)" | translates the game's own code and compiles it with the bundled compiler | 10 min on a Ryzen 9, up to 30 on a slow laptop |
| **Ready** | the Play button lights up | — |

Close the window half-way and nothing is lost: press `Play.bat` again and it carries on from where it stopped —
downloads resume, unpacking skips files that are already there, the build picks up its finished pieces.

When it says **Ready**, press **Play**.

The first time, Windows may ask whether PowerShell may run — say yes (it is the window itself).

---

## Step 3 — Play

**Keyboard:**

| Switch | Key |
|---|---|
| A / B / X / Y | K / J / L / I |
| L / R | Q / E |
| ZL / ZR | 1 / 3 |
| + / − | Enter / Backspace |
| Move | W A S D |
| D-pad | Arrow keys |

In game, **F1** opens the settings menu (bindings, picture size, sound, fullscreen).

**Expected so far:** the game runs; it stops in the middle of the game's own startup code (inside the switch's
`printf` routines) while an address in the middle of a function is called — the port is not at the title screen
yet. `setup-log.txt` beside the exe has every setup line and `lasrecomp.log` the game's.

---

## Doing it by hand (if you'd rather)

1. Download `dump-part-00.zip`, `dump-part-01.zip`, `dump-part-02.zip` from
   **https://github.com/Coolsbiii/kirbys-return-to-dream-land-pc/releases/tag/kirby-dump** (5.35 GB).
2. With 7-Zip, extract all three into the same folder `C:\KirbyPC\game`. It must end up with exactly one `exefs`
   and one `romfs` at the top:

```
C:\KirbyPC\game\
   exefs\
     main      main.npdm      sdk      subsdk0      rtld
   romfs\
     (6,084 files)
```

3. Start `lasrecomp.exe`, press **Game folder**, pick `C:\KirbyPC\game`.
4. Press **Play** and wait for the first-launch build (the bar shows the percentage).
5. Press **Play** again to start the game.

---

## Where everything lives

| What | Where |
|---|---|
| The program | `C:\KirbyPC\lasrecomp.exe` |
| The game files | `C:\KirbyPC\game\exefs` and `C:\KirbyPC\game\romfs` |
| Saves | `C:\KirbyPC\data\save\` (a backup is made at every launch) |
| Settings | `C:\KirbyPC\data\larecomp.ini` |
| Setup log | `C:\KirbyPC\setup-log.txt` |
| The log of the last game run | `C:\KirbyPC\data\lasrecomp.log` (earlier runs: `lasrecomp-backup-*.log`) |
| What setup remembered | `%LOCALAPPDATA%\KirbyPC\setup.ini` |

---

## If something goes wrong

| What you see | What it means | What to do |
|---|---|---|
| "Only … GB free" | Windows is short of disk space | free about 14 GB, press Set it up again |
| The download stops part-way | the connection dropped | leave it, or close and press `Play.bat` again — it resumes where it stopped |
| "This copy is another version of the game (build ID …)" | a different dump (another region or an update) | use the game files the window downloads |
| The build bar doesn't move for a long time | the compiler is on one very large file | leave it; a slow laptop takes up to 30 minutes |
| It stops with "no function at …" | the port stopped on a call it doesn't know yet | that is the current state of the port, see above |
| Anything else | — | send `setup-log.txt` and `data\lasrecomp.log` |

---

## The whole thing at a glance

| Step | What | Time |
|---|---|---|
| 1 | download + unzip the program (81 MB) | 1 minute |
| 2 | `Play.bat` → **Set it up**: downloads (5.35 GB), unpacks, builds | 20 to 50 minutes, once |
| 3 | **Play** | — |

---

## Advanced: building the game files from your own NSP

The same files the release carries, made from your own copy of the game. Linux or macOS with the usual tools:

1. Take your own copy of the game as an NSP (title id `01006B601380E000`, version 1.0.0).
2. Put a `prod.keys` beside it (one that reaches key generation 15 — for example the THZoria `NX_Firmware` one).
3. `scripts/ci/fetch_kirby_dump.sh <out folder>` in this repository does the whole job: it downloads the archive,
   unpacks the 7z, runs `hactool -t pfs0` for the container, reads the ticket's title key, runs `hactool -t nca`
   for the ExeFS and RomFS, and writes `out/exefs` + `out/romfs`.
4. Point the program at `out` (`lasrecomp.exe --game-files out --data-dir C:\KirbyPC\data`).

Everything that process learned about this game — module sizes, build IDs, function counts — is in
[`docs/kirby-plan.md`](docs/kirby-plan.md), and the pin numbers are in `tools/data/kirby-pins.json`.
