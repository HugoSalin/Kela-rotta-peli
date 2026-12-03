# Combat: where things are, and how to edit stages

## Folders

| Folder      | What is in it |
|-------------|---------------|
| `arena/`    | One combat: the rules (`arena.gd`), the scene every stage inherits (`arena.tscn`), the hex grid, the player's selection and the view that draws it all. |
| `entities/` | Every kind of piece (player, enemies, desk, goal, ...), their base class, the player's abilities, and `kinds.gd`, the list of kinds a stage can paint. |
| `cards/`    | The explanation cards shown the first time the player meets a piece or opens an ability's `?`. |
| `skins/`    | One skin per kind of piece: the image it is drawn with. |
| `tiles/`    | The tile sets stages are painted with: floor, decoration and pieces. |
| `stages/`   | The stages, and `stage_list.tres`: their order and which are played. |
| `loop/`     | A stand-in for the real game that plays the stages one after another. |
| `tools/`    | `make_piece_tiles.gd`, which draws the piece tiles. |
| `tests/`    | The automated tests. |

The editor tools are in `addons/combat_stage_tools/` and are turned on in
Project > Project Settings > Plugins.

## The Combat stages dock

A dock named **Combat stages** (next to FileSystem / History) lists every stage in the
order they are played.

- **Drag** a stage up or down to change when it is played.
- **The checkbox** puts the stage in play (ticked) or skips it (unticked). A skipped stage
  keeps its place, so ticking it again puts it back where it was. Clicking the name only
  selects the row.
- **The pencil** on a row (or double-clicking it) opens the stage; **the play button**
  plays only that stage.
- **New stage** at the bottom makes a stage, adds it at the end and opens it.

The order is saved in `stages/stage_list.tres` as soon as you change it. A stage file made
some other way (e.g. by copying one) is added to the end of the list the next time the
dock looks, and a deleted one is dropped.

## Make a stage

1. **New stage** in the Combat stages dock. (By hand: right-click `arena/arena.tscn` >
   New Inherited Scene, and save it in `stages/`.)
2. Select **Background** in the Scene dock and paint the room with floor tiles in the
   **TileMap** panel at the bottom. Every painted cell is floor; empty cells are walls.
3. Select **Entities** and paint the pieces. The palette on the left of the TileMap panel
   lists them by name:

   | Piece | What it does |
   |---|---|
   | Player start | Where the player begins. Exactly one per stage. |
   | Rival | Walks toward the player; every third turn dashes 2 cells after a warning. |
   | Intern | A rival that dashes every turn and gives up sooner. |
   | Manager | A rival that never gives up and can't be shoved. |
   | Desk | Blocks the way; the player can throw it. |
   | Pillar | Blocks the way and the line of sight. |
   | Office chair | Shoved, it rolls and pushes a rival along. |
   | Key card | Locks the goal until the player picks it up. |
   | Wet floor | Whoever steps straight onto it slides on. |
   | Elevator (brings rivals) | A new rival steps out every 4 turns. |
   | Goal | Ending a turn on it wins, unless something locks it. |
   | Document: application / CV / tax card | Like the key card; each is named in the objective. |

4. Select the root **Arena** node and set the objective in the Inspector. A stage can have
   several; the player wins when any one is met:
   - **Goal Name**: needed if you painted a goal. The objective reads "Reach the <name>."
   - **Queue Turns**: the player wins after surviving this many turns (-1 for none).
   - **Defeat Enemies**: the player wins when every rival has given up.
5. Paint decoration on **Backdrop** (drawn under the floor: walls, windows) and **Decor**
   (drawn over the floor: rugs, plants, papers). Neither changes the game.
6. Save (Ctrl+S). The stage is checked and any problem is written to the Output panel:
   no Player start or more than one, a piece with no floor under it, a goal without a name,
   no way to win...
7. Play it with the play button on its row in the dock, or **F6** (Run Current Scene).

The automated tests check that every stage, played or skipped, can be won.

## Change how a piece looks

1. Put the image anywhere in the project, e.g. `art/desk.png`.
2. Double-click `skins/desk.tres` and drag the image onto **Texture** in the Inspector.
3. If needed, adjust **Fit** (scale the image to fit a cell, keeping its shape), **Scale**
   and **Offset** (in pixels from the cell's center).

The game draws the image in place of the plain shape; labels, health dots and warnings stay
on top. The piece tiles in the palette and on painted stages are redrawn by themselves
within a second. If they ever aren't, use **Project > Tools > Combat: Redraw piece tiles**.
Clear Texture to get the plain shape back.

## Change the floor and decoration tiles

`tiles/floor_tiles.tres` and `tiles/decor_tiles.tres` are yours to edit: open one and drag
your own image into the TileSet panel to add an atlas, or edit `floor_tiles.png` /
`decor_tiles.png`. Floor tiles must be hexes of 80 x 70 pixels to fit the cells; decor
tiles are 32 x 32 squares. No tool writes over these two.

`tiles/piece_tiles.tres` and `tiles/pieces/` are made by the tool: change pieces through
their skins instead.

## Add a new kind of piece

1. Make its class in `entities/`.
2. Add it at the **end** of `Kinds.ALL` in `entities/kinds.gd`, with the name the palette
   shows. Painted stages refer to pieces by their place in that list, so never reorder it.
3. Right-click `skins/` > Create New > Resource > PieceSkin, saved as `<kind>.tres`.
4. **Project > Tools > Combat: Redraw piece tiles** adds its tile to the palette.
