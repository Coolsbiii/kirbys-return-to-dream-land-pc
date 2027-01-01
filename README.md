# Kirby's Return to Dream Land Deluxe on PC

A native Windows / Linux application that runs *Kirby's Return to Dream Land Deluxe* (Nintendo Switch, 2023) from your
own extracted game files, on the static-recompilation stack of [LAS Recomp](https://github.com/peiikai/LASRecomp) and
[Dreamstar Recomp](https://github.com/pixelnorth/DreamstarRecomp), with a Vulkan renderer.

**No game code and no game files are included.** You need your own copy of the game, already extracted: the folder
with `exefs` and `romfs` in it. On the first launch the app builds the game code on your PC from your own files (a few
minutes, once).

## Features

- Any resolution, dynamic resolution, ultrawide
- HDR10, SMAA, FSR 1, sharpening, anisotropic filtering
- Mods: RomFS replacements and HD texture packs (`docs/mods.md`)
- Save backups at each launch, restore, and import of a save made with a Switch save manager
- Keyboard and controller, in-game menu (F1)

## Requirements

- Windows 10 or 11, x64, a CPU with AVX2 (or Linux x86-64 with AVX2)
- A GPU with a Vulkan 1.3 driver
- Your own extracted *Kirby's Return to Dream Land Deluxe* (`exefs` + `romfs`)

## Play

See [README-PC.md](README-PC.md) for the five steps on your PC. In short: unzip, start `lasrecomp.exe`, pick your
game folder, wait for the first-launch build, then **Play**.

## Build from source

MSYS2 UCRT64 (`tools/setup_windows.ps1`), then from this folder: `make`, `make deps-windows`, `tools/fetch_zig.sh`,
`make dist`.

## Licence and credits

MIT (see `LICENSE`). Based on LAS Recomp by peiikai and Dreamstar Recomp by pixelnorth. Third-party components and
their licences: `THIRD-PARTY-NOTICES.txt`. Kirby is a trademark of Nintendo / HAL Laboratory; this project is not
affiliated with or endorsed by them. Launcher art: Nintendo's official Kirby's Return to Dream Land Deluxe logo,
key artwork, cover art, Kirby artwork and ability icon, and official Xbox, PlayStation and Switch controller
renders, shown in the launcher to identify the game and the supported controllers.
