# Kela-rotta

A turn-based hex-grid game made with Godot, in English and Finnish.

2060. Kela has taken over the world, and a virus called Kelarotta is turning people into
rats. The only cure is to get off Kela's benefits, and the only way off them is to reach
the top floor of the Kela office and face its owner. Joona, a rat with a job application,
is going to take Kela apart from the inside.

## Setup

1. Install [Godot 4.7](https://godotengine.org/download) (the standard version, not .NET).
2. Clone this repository.
3. Open Godot, click **Import**, and pick `Project/project.godot`.
4. Press **F5** to play.

To play without Godot, run the Windows build (`Kela-rotta.exe`) or the Linux build
(`Kela-rotta.x86_64`, 64-bit; unpack it and run it, or `chmod +x` it first if it lost its
permission to run), or install the Android build (`Kela-rotta.apk`) on a phone or tablet.
Progress is saved on the device.

## Playing

Three modes:

- **Story**: every floor up to the Owner, with the story told on the way and Ritva, Joona's
  ally inside Kela, to talk to. Caught? Undo the losing turn, or restart the floor.
- **Speedrun**: 5 floors against the clock.
- **Hardcore**: every floor in one go. Caught once, and you start over from floor 1.

Speedrun and Hardcore keep a table of the ten best runs, under the name you type when a run
makes it, and the story keeps your fewest turns on each floor: see **High scores** on the
main menu.

Click a cell, or move the cursor with **W A S D** and press **Enter** or **Space**. Keys
**1–4** choose the rat's abilities. **R** restarts the floor, **Escape** pauses,
**F11** switches full screen. The arrow keys pan the camera, the mouse wheel zooms.
**Settings > Language** switches between English and Finnish (suomi).

On a touch screen, tap a cell to aim, then tap it again to confirm. Drag to pan, pinch to
zoom.

## Build

With the Godot 4.7.1 export templates installed (Editor > Manage Export Templates), use
**Project > Export**, or:

```
godot --headless --path Project --export-release "Windows Desktop" ../build/Kela-rotta.exe
godot --headless --path Project --export-release "Linux" ../build/Kela-rotta.x86_64
godot --headless --path Project --export-release "Android" ../build/Kela-rotta.apk
```

Android also needs the Android SDK and a Java JDK (set in Editor Settings > Export >
Android) and a signing key; see "Build for Windows, Linux and Android" in the Project Guide.

## Working on the game

Everything about making levels, changing art and using the editor tools is in the
**Project Guide**: in the Godot editor, open **Project > Tools > Project Guide**.
The same text is in [`Project/GUIDE.md`](Project/GUIDE.md).

## Tests

```
godot --headless --path Project --script res://tests/arena_test.gd
```
