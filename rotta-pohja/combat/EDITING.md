# Editing combat stages in the Godot editor

The **Combat stage tools** plugin is turned on in the project settings
(Project > Project Settings > Plugins). It keeps the stage tiles up to date and adds
two commands under **Project > Tools**.

## Change how a piece looks

Every kind of piece has a skin in `combat/skins/<kind>.tres` (`desk.tres`,
`player.tres`, `enemy.tres`, `elevator.tres`, ... and `paperwork.tres` for thrown
paperwork).

1. Put your image anywhere in the project, e.g. `art/desk.png`.
2. Double-click `combat/skins/desk.tres` in the FileSystem dock.
3. Drag the image onto **Texture** in the Inspector.
4. Adjust it if needed:
   - **Fit**: on, the image is scaled to fit a cell (64 x 64), keeping its shape. Off,
     it is drawn at its own size.
   - **Scale**: grows or shrinks it after fitting.
   - **Offset**: moves it from the cell's center, in pixels.

The game draws the texture in place of the plain shape. The labels, motivation dots,
dash warnings and the darkening of a stunned rival or a locked goal stay on top of it.
Clear Texture to get the plain shape back.

The plugin draws the piece tiles again by itself (after half a second), so the pieces
painted on the stages show the new look in the editor too. If it ever doesn't, use
**Project > Tools > Combat: Redraw piece tiles**.

## Paint the floor and the decoration

A stage has four tile layers. Select one in the Scene dock, then paint in the
**TileMap** panel at the bottom of the editor.

| Layer        | Tile set                 | What it does                                                    |
|--------------|--------------------------|-----------------------------------------------------------------|
| `Backdrop`   | `combat/decor_tiles.tres` | Only for the eye, drawn under the floor: walls, windows, outside. |
| `Background` | `combat/floor_tiles.tres` | The room. **Every painted cell is floor**, whichever floor tile it has; an empty cell is a wall. |
| `Decor`      | `combat/decor_tiles.tres` | Only for the eye, drawn over the floor and under the pieces: rugs, plants, papers. |
| `Entities`   | `combat/piece_tiles.tres` | The pieces (see below).                                         |

Nothing on `Backdrop` or `Decor` changes the game. The decor tiles are 32 x 32 squares,
not hexes, so they can go anywhere.

To use your own art, open `floor_tiles.tres` or `decor_tiles.tres` and drag an image
into the **TileSet** panel's atlas list, or edit `floor_tiles.png` / `decor_tiles.png`.
New floor tiles must be hexes of 80 x 70 to fit the cells. These two tile sets are yours:
no tool writes over them.

## Make a new stage

1. **Project > Tools > Combat: New stage...**, type a name, press Create. The stage is
   saved as `combat/stages/NN_name.tscn`, numbered after the last stage, and opened.
   (By hand: right-click `combat/arena.tscn` > New Inherited Scene, and save it in
   `combat/stages/`.)
2. Select **Background** and paint the room's shape with floor tiles.
3. Select **Entities** and paint the pieces with the tiles of `piece_tiles.tres`:
   player start, rival, intern, manager, desk, pillar, office chair, key card, wet floor,
   elevator (it brings a rival every 4 turns), goal, and the three documents.
4. Select the root **Arena** node and set the objective in the Inspector:
   - **Goal Name**: what the goal is called, if you painted one ("Reach the elevator.").
   - **Queue Turns**: the player wins after this many turns (-1 for none).
   - **Defeat Enemies**: the player wins when every rival has given up.
5. Paint `Backdrop` and `Decor` as you like.
6. Save (Ctrl+S). The plugin checks the stage and writes any problem to the Output panel:
   no player or more than one, a piece with no floor under it, a goal without a name, no
   objective...
7. Press **F6** (Run Current Scene) to play the stage on its own. The stage loop
   (`combat/loop_prototype.tscn`) plays every stage in the order of the file names.

## Adding a new kind of piece

Add it at the end of `Kinds.ALL` in `combat/kinds.gd`, make a skin for it in
`combat/skins/`, and run **Combat: Redraw piece tiles**: it adds the kind's tile.
