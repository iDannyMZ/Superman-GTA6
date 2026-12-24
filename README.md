# SUPERMAN v1 by DannyMZ

A Superman mod for Grand Theft Auto VI. Single player only.

**[Download the latest version](https://github.com/iDannyMZ/Superman-GTA6/releases/latest)**

## What you can do

- Levitate, fly fast and go up to 1200 mph, in and out of water
- Launch into the sky, crash into the ground and break it
- Run at super speed on foot
- Punch, and lock on to people and cars, by hand or automatically
- Heat vision with four laser types: burn, slice, blast and auto-aim heads
- Grab, carry and throw people, bodies and cars
- Rip drivers and pilots out of cars, planes and helicopters, and take them over
- People run in fear and call the police. Stop the caller in time
- Be invincible, or play with Super HP: 10,000 health, an HP bar and slow healing
- Change keys, controller buttons, speeds, forces, field of view and volume in the in-game menu
## You need

Install these first and make sure they work. They are not included.

- [VISE](https://github.com/letilav0/VISE/releases) 0.9.1 or newer. 0.9.7 is best: Windows Defender can stop a file of older ones (`vise-luau.asi`)
- [ViceHook](https://github.com/0x000NULL/vicehook) (the mod was made with 0.28.1), its own download, with `ViceLua.asi` or `ViceMenu.asi`. The `ViceHook.dll` that comes with VISE is not enough

## Install

1. If you have an older version of this mod, delete it first (see [Remove](#remove)).
2. Close the game.
3. Download the zip from [Releases](https://github.com/iDannyMZ/Superman-GTA6/releases/latest) and unpack it.
4. Copy its two folders, `packages` and `mods`, into the folder with `vodka.exe`. In the launcher: Mods, Open folder, then one folder up. Say yes when Windows asks to merge folders.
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
| 3 | Laser type: burn, slice, blast, auto-aim heads |
| 5 | Car: driver out / get in (choose what it does under Combat) |
| Space (double tap) | Take off / drop |
| Space (hold, on the ground) | Launch into the sky |
| Space / Ctrl | Fly up / down |
| Shift | Faster with every press, up to five times. On foot: double tap for super speed |
| Z | Freelook |
| W A S D | Move |

Every controller button can be changed too, under Controller. The buttons it comes with are listed in the README.txt of the download.

## Other mods

The mod works beside other VISE and ViceHook mods.

- Two mods on one key: change ours in the menu, under Keys or Controller.
- Before you use another mod's teleport or noclip, land and turn the powers off.
- Another mod's god mode ends when you turn the powers off with **Invincible** on. Turn it on again there.

The README.txt in the download says what to do if something does not start.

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
