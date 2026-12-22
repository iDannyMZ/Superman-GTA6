# SUPERMAN v1 by DannyMZ

A Superman mod for Grand Theft Auto VI. Single player only.

**[Download the latest version](https://github.com/iDannyMZ/Superman-GTA6/releases/latest)**

## What you can do

- Levitate, fly fast and go hyper speed, in and out of water
- Launch into the sky and dive into the ground
- Punch, and lock on to people and cars
- Heat vision with three laser types: burn, slice and blast
- Grab and throw people, bodies and cars
- Change keys, speeds, forces, field of view and volume in the in-game menu

## You need

Install these first and make sure they work. They are not included.

- [VISE](https://github.com/letilav0/VISE/releases) 0.9.1 or newer. 0.9.7 is best: Windows Defender can stop a file of older ones (`vise-luau.asi`)
- [ViceHook](https://github.com/0x000NULL/vicehook) (the mod was made with 0.28.1), its own download, with `ViceLua.asi` or `ViceMenu.asi`. The `ViceHook.dll` that comes with VISE is not enough

## Install

1. If you have an older version of this mod, delete it first (see [Remove](#remove)).
2. Close the game.
3. Download the zip from [Releases](https://github.com/iDannyMZ/Superman-GTA6/releases/latest) and unpack it.
4. Copy its two folders, `packages` and `mods`, into the `VODKA` folder inside your game folder. Say yes when Windows asks to merge folders.
5. Start the game. The menu opens by itself. Choose **Powers** to become Superman.

**Using larp-more-better (0.8.1)?** Use its `bin` folder (the one with `larp.exe`) instead of the `VODKA` folder. This has not been tried in the game yet, so please report how it goes.

**Is your `ViceHook.dll` in another mods folder?** Then move `scripts\superman_pose` and the three `.asi` files of `mods` to that folder. `packages` and `mods\stream` stay where they are. Do not keep two copies.

## Keys

All of them can be changed in the menu, under Keys.

| Key | Action |
| --- | --- |
| M | Open the menu |
| P | Powers on / off |
| Left click | Punch / throw |
| Right click | Grab / let go |
| Middle click | Lock on (person or car) |
| 1 | Heat vision (hold) |
| 2 | Glowing eyes |
| 3 | Laser type: burn, slice, blast |
| B | Smash / launch (hold) / dive |
| Space (double tap) | Take off / drop |
| Space / Ctrl | Fly up / down |
| Shift | Fast, again for hyper speed |
| Z | Freelook |
| W A S D | Move |

## Settings

Change settings in the menu, or in `VODKA\mods\superman_settings.ini`, even while the game runs. The game writes that file the first time you play.

It is the only file you may change. If another file of the mod is changed or missing, the mod turns itself off and says which file it is. Installing it again repairs it.

## Remove

Delete these from your `VODKA` folder:

- `packages\superman`
- `mods\scripts\superman_pose`
- `mods\stream\superman`
- `mods\superman_fov.asi`
- `mods\superman_gore.asi`
- `mods\superman_guard.asi`
- `mods\superman_settings.ini`

Made by DannyMZ.

This is an unofficial fan-made mod. It is not affiliated with Rockstar Games, Take-Two or DC.
portwatch-verify-aqmgq0p8hnat
