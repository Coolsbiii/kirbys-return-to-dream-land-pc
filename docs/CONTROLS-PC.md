# Controls on PC

Every Switch input is driven by a keyboard key and by a controller button. Both sets are remappable in game:
open the menu with **F1** and pick the **Controls** tab, or edit `larecomp.ini` next to the exe
(`bind_key_<input> = <key name>`, `bind_pad_<input> = <pad button>`; only the bindings that differ from the
defaults are written).

## Default keyboard

| Switch input | Key |
|---|---|
| A | K |
| B | J |
| X | L |
| Y | I |
| L / R | Q / E |
| ZL / ZR | 1 / 3 |
| + (Plus) / − (Minus) | Enter / Backspace |
| Left stick | W A S D |
| D-pad | Arrow keys |
| Left stick click / Right stick click | F / Numpad 0 |
| Right stick | Numpad 8 / 4 / 5 / 6 |

The overlay menu: **F1** or **Esc**. Fullscreen: **F11**. Frame dump: **F9**.

## Default controller (Nintendo layout by position)

A = east, B = south, X = north, Y = west, L / R = the shoulders, ZL / ZR = the triggers, + / − = Start / Back,
the D-pad is the D-pad, the sticks are the sticks, L3 / R3 = stick clicks.

On a pad whose buttons are physically labelled differently (Xbox, PlayStation), _Confirm button_ in the
Controls tab swaps the bottom and right buttons so A lands where the pad's bottom button is.

The menu opens with **Home** (or Back + Start held together) on a controller.

## Menus

The start screen and the overlay menu have their own navigation (D-pad or left stick to move, A to confirm, B
to go back), which does not depend on the game bindings and can't lock you out.

## Where the settings and logs live

- `larecomp.ini` next to the exe: bindings, video, sound.
- `lasrecomp.log` next to the exe: the last run's log (earlier ones are `lasrecomp-backup-*.log`).

## Shake and tilt

**Shake and tilt have a button-only path: the game's motion is not needed.** Motion (the six-axis sensor) is
reported at rest, and any motion the game asks for has a button binding that does the same job — the exact
binding is written here once the game's own motion moments are checked on hardware (see the open list at the
bottom of `README-PC.md`).
