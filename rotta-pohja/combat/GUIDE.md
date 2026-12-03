# Project guide: making combat floors

This guide is also in the editor: **Project > Tools > Project Guide**.

A combat floor (a *stage*) is a small hex-grid room where the rat dodges rival job-seekers.
You make stages by painting them, like in a paint program, and you change how pieces look
by swapping their images. No code needed for either.

## The Godot editor in 1 minute

| Where | What it is |
|---|---|
| Top middle: **2D / 3D / Script / Game** | Switches the big main view. Stages are edited in **2D**: click it if you see code or an empty 3D space. |
| Left top: **Scene** | The parts (*nodes*) of the open scene. Click one to select it. |
| Left bottom: **FileSystem** | The project's files. Double-click a scene (`.tscn`) to open it, a resource (`.tres`) to edit it. **Combat stages** is a tab next to it. |
| Right: **Inspector** | The settings of whatever is selected. |
| Bottom: **TileMap**, **Output** ... | Panels. **TileMap** appears when a painting layer is selected; **Output** shows messages. |
| Top right: play buttons | **F6** runs the scene that is open. (**F5** runs the project's main scene; none is set yet.) |

Save with **Ctrl+S**. Undo with **Ctrl+Z**.

## Play the game

- **One stage**: the play button on its row in **Combat stages**, or open it and press **F6**.
- **The whole run** (How to play pages, then every floor in order): open
  `combat/loop/loop_prototype.tscn` and press **F6**.
- In the game the camera pans with the arrow keys or by dragging with the right mouse
  button; **C** centers it on the rat.

## The Combat stages dock

A tab next to **FileSystem**, bottom left. It lists every stage in the order they are played.

- **Drag** a row up or down to change the order.
- **The checkbox**: ticked is played, unticked is skipped. A skipped stage keeps its place.
- **The pencil** (or double-click) opens the stage. **The play button** plays only it.
- **New stage** makes an empty stage, adds it at the end and opens it.

Changes are saved right away.

## Make a new stage

1. **New stage** in the Combat stages dock, give it a name.
2. Make sure the main view is on **2D**.
3. **Paint the floor.** In the Scene dock, select **Background**. The **TileMap** panel opens
   at the bottom. Click a floor tile in it, then click or drag on the grid. Painted cells
   are floor; everything else is wall.
4. **Place the pieces.** Select **Entities** and paint pieces the same way. The list on the
   left of the TileMap panel names each piece. You need exactly one **Player start**.
5. **Set how to win.** Select the top node, **Arena**, and fill in the Inspector. Any one
   of these is enough to win:
   - **Goal Name**: if you placed a Goal. The game says "Reach the *name*."
   - **Queue Turns**: win by surviving this many turns (-1 = off).
   - **Defeat Enemies**: win when every rival has given up.
6. **Decorate** (optional). **Backdrop** is drawn under the floor (walls, windows),
   **Decor** over it (rugs, plants). They don't affect the game.
7. **Save** (Ctrl+S). The stage is checked; problems such as a missing Player start or a
   piece with no floor under it appear in **Output**.
8. **Play it** with the play button in the dock.

### Painting tools

At the top of the TileMap panel:

| Tool | Key | Use |
|---|---|---|
| Paint | D | Click or drag to paint. |
| Line / Rect | L / R | Drag a line or a filled rectangle. |
| Bucket | B | Fill an area. |
| Eraser | E | Remove tiles. Right-click also erases with any tool. |
| Picker | P | Click a painted cell to pick its tile. |

Zoom the view with the mouse wheel, pan by dragging with the middle mouse button.

## Edit an existing stage

Open it from the dock (pencil) or from `combat/stages/` in FileSystem, then paint, erase and
change settings as above, and save. To start from a copy: right-click the stage in
FileSystem > **Duplicate**; the copy shows up at the end of the dock.

## The pieces

| Piece | What it does |
|---|---|
| Player start | Where the rat begins. Exactly one per stage. |
| Rival | Walks toward the rat; every third turn dashes 2 cells after a warning. |
| Intern | A rival that dashes every turn and gives up sooner. |
| Manager | A rival that never gives up and can't be shoved. |
| Desk | Blocks the way; the rat can throw it. |
| Pillar | Blocks the way and throws. |
| Office chair | Shoved, it rolls and pushes a rival along. |
| Key card | Locks the goal until picked up. |
| Wet floor | Whoever steps straight onto it slides on. |
| Elevator (brings rivals) | A new rival steps out every 4 turns. |
| Goal | Ending a turn on it wins, unless something locks it. |
| Document: application / CV / tax card | Like the key card; named in the objective. |

Players see a card explaining each piece the first time they meet it.

## Skins: change how a piece looks

Each kind of piece has a *skin* in `combat/skins/` (`desk.tres`, `player.tres`, ...).

1. Drag your image (PNG) from your computer into the FileSystem dock, e.g. into an `art`
   folder.
2. Double-click the skin, e.g. `combat/skins/desk.tres`. It opens in the Inspector.
3. Drag the image from FileSystem onto the skin's **Texture** slot.
4. Adjust if needed: **Fit** scales it to a cell, **Scale** and **Offset** (pixels from
   the cell's center) fine-tune it.

The game, the cards, the How to play pages and the painting palette all update by themselves.
If the palette doesn't, use **Project > Tools > Combat: Redraw piece tiles**. Clear
**Texture** (right-click > Clear) to go back to the plain shape.

## Floor and decoration tiles

To add your own floor or decor art, double-click `combat/tiles/floor_tiles.tres` or
`decor_tiles.tres`, and drag an image into the **TileSet** panel at the bottom. Floor tiles
are hexes of 80 x 70 pixels; decor tiles are 32 x 32 squares. Don't edit
`piece_tiles.tres` or `tiles/pieces/`: those are drawn from the skins.

## The How to play pages

Shown before the first floor and from the **How to play** button.

- **Text**: open `combat/intro/intro.tscn`, select a page's **Title** or **Text** in the
  Scene dock and edit **Text** in the Inspector.
- **Pictures**: each page shows a tiny live stage from `combat/intro/boards/`. Edit those
  like any stage. On the page's **Board** node, **Ability** picks whose green cells show
  and **Rivals Warn** shows a coming dash.
- **New page**: duplicate a page node (Ctrl+D) under **Pages** and change it.

## Where things are

| Folder | What is in it |
|---|---|
| `combat/stages/` | The stages, and `stage_list.tres` (their order). |
| `combat/skins/` | One skin per kind of piece. |
| `combat/tiles/` | The tile sets for floor, decoration and pieces. |
| `combat/intro/` | The How to play pages and their boards. |
| `combat/loop/` | Plays all stages in a row (a stand-in for the full game). |
| `combat/arena/` | The rules and the scene every stage is built on (`arena.tscn`). |
| `combat/entities/` | The code of every piece and the rat's abilities. |
| `combat/cards/` | The cards that explain pieces and abilities. |
| `combat/tests/`, `combat/tools/` | Automated tests; the tool that draws piece tiles. |
| `addons/combat_stage_tools/` | The editor tools: the dock, this guide, stage checks. |

## For programmers: add a new kind of piece

1. Make its class in `combat/entities/`.
2. Add it at the **end** of `Kinds.ALL` in `entities/kinds.gd`, with its palette name.
   Stages refer to pieces by their place in that list, so never reorder it.
3. Right-click `combat/skins/` > Create New > Resource > PieceSkin, save as `<kind>.tres`.
4. **Project > Tools > Combat: Redraw piece tiles**.

Run the tests: `godot --headless --path rotta-pohja --script res://combat/tests/arena_test.gd`.
They also check that every stage can be won.
