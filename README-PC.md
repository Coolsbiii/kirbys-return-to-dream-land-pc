# Play it on your PC

**New to this? Read [SETUP.md](SETUP.md)** — the whole thing written out for a first-timer, with how long each
step takes and what to do if something looks wrong.

The short version:

1. Unzip `kirby-rtdl-pc-setup-<version>.zip` somewhere you can write to (not under Program Files: saves and
   settings live next to the exe).
2. Double-click **`Play.bat`**.
3. Press **Set it up**. The window downloads the game files (5.35 GB, from the `kirby-dump` release), unpacks them
   into `game\`, and builds the game code — a progress bar with the minutes left for each step. Nothing else to do.
4. Press **Play** when it says Ready.

`Setup.bat` opens the same window. `lasrecomp.exe` on its own is the older route: pick your game folder (the one
with `exefs` and `romfs` in it), wait for the build, press Play.

## Controls

Keyboard and controller, the whole list with the defaults: [docs/CONTROLS-PC.md](docs/CONTROLS-PC.md). The
launcher's **CONTROLS** page shows the keyboard keys and the official controller pictures; in game, open the
menu with **F1** to see and change every binding, the video and sound settings, the resolution, and to
reset them.

## Where things live

- `lasrecomp.log` next to the exe: the log of the last run (the earlier ones are `lasrecomp-backup-*.log`).
- `larecomp.ini` next to the exe: the settings.
- `save/`: the saves. Backups are made at each launch.

## What is not confirmed yet

- A full playthrough (the game code is still being brought up past its first screens).
- The 60 fps / frame-rate options and ultrawide on this title.
- Any pad beyond a standard XInput one.
- Anything on an AMD card: `docs/AMD-7900GRE.md` has the rows to fill in on the RX 7900 GRE once the first run
  on it is made.
