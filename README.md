# Kela-rotta

A turn-based hex-grid game made with Godot.

## Setup

1. Install [Godot 4.7](https://godotengine.org/download) (the standard version, not .NET).
2. Clone this repository.
3. Open Godot, click **Import**, and pick `Project/project.godot`.
4. Press **F5** to play.

## Working on the game

Everything about making levels, changing art and using the editor tools is in the
**Project Guide**: in the Godot editor, open **Project > Tools > Project Guide**.
The same text is in [`Project/GUIDE.md`](Project/GUIDE.md).

## Tests

```
godot --headless --path Project --script res://tests/arena_test.gd
```
