# Play it on your PC

Five steps.

1. Unzip `kirby-rtdl-pc-setup-<version>.zip` somewhere you can write to (not under Program Files: saves and
   settings live next to the exe).
2. Start `lasrecomp.exe`.
3. Press **Game folder** and pick the folder that holds your own extracted game files: it must contain
   `exefs` (with `main` inside) and `romfs`.
4. Wait for the first-launch build. The app recompiles the game code from your files once (several minutes;
   the progress bar says where it is). After that it starts at once.
5. Press **Play**.

## Controls

The keyboard and the pad use the same bindings as the rest of the recomp stack (honestly: this port's
bindings are the LAS Recomp ones until `docs/CONTROLS-PC.md` lands). Open the in-game menu with **F1** to see
and change every binding, the video and sound settings, the resolution, and to reset them.

## Where things live

- `lasrecomp.log` next to the exe: the log of the last run (the earlier ones are `lasrecomp-backup-*.log`).
- `larecomp.ini` next to the exe: the settings.
- `save/`: the saves. Backups are made at each launch.

## What is not confirmed yet

- A full playthrough.
- The 60 fps / frame-rate options and ultrawide on this title.
- Any pad beyond a standard XInput one.
