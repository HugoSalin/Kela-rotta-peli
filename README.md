# Kela-rotta

A turn-based hex-grid game made with Godot.

## Setup

1. Install [Godot 4.7](https://godotengine.org/download) (the standard version, not .NET).
2. Clone this repository.
3. Open Godot, click **Import**, and pick `Project/project.godot`.
4. Press **F5** to play.

To play without Godot, download the Windows build (`Kela-rotta.exe`) and run it. Progress
is saved on the computer.

## Playing

Click a cell, or move the cursor with **W A S D** and press **Enter** or **Space**. Keys
**1–4** choose the rat's abilities. **Z** takes the last turn back, **R** starts the floor
again, **Escape** pauses, **F11** switches full screen.

## Build the Windows version

With the Godot 4.7.1 export templates installed (Editor > Manage Export Templates), use
**Project > Export > Windows Desktop**, or:

```
godot --headless --path Project --export-release "Windows Desktop" ../build/Kela-rotta.exe
```

## Working on the game

Everything about making levels, changing art and using the editor tools is in the
**Project Guide**: in the Godot editor, open **Project > Tools > Project Guide**.
The same text is in [`Project/GUIDE.md`](Project/GUIDE.md).

## Tests

```
godot --headless --path Project --script res://tests/arena_test.gd
```
