# Project guide

This guide is also in the editor: **Project > Tools > Project Guide**.

The year is 2060 and Kela owns the world. Joona, a rat on benefits like everyone else,
climbs Kela's office floor by floor to take it apart from the inside (see Story mode).
Each floor (a *stage*) is a small hex-grid room where Joona dodges rival job-seekers.
You make stages by painting them, like in a paint program, and you change how pieces look
by swapping their images. No code needed for either.

## The Godot editor in 1 minute

| Where | What it is |
|---|---|
| Top middle: **2D / 3D / Script / Game** | Switches the big main view. Stages are edited in **2D**: click it if you see code or an empty 3D space. |
| Left top: **Scene** | The parts (*nodes*) of the open scene. Click one to select it. |
| Left bottom: **FileSystem** | The project's files. Double-click a scene (`.tscn`) to open it, a resource (`.tres`) to edit it. |
| Right: **Inspector** | The settings of whatever is selected. **Combat stages** is under it. |
| Bottom: **TileMap**, **Output** ... | Panels. **TileMap** appears when a painting layer is selected; **Output** shows messages. |
| Top right: play buttons | **F5** plays the game; **F6** plays only the scene that is open. |

Save with **Ctrl+S**. Undo with **Ctrl+Z**.

## Play the game

- **One stage**: the play button on its row in **Combat stages**, or open it and press **F6**.
- **The whole game**: press **F5**. It opens on the main menu (see below).
- In the game the camera starts on the middle of the room and, from the first turn,
  follows the rat smoothly. It pans with the arrow keys or by dragging with the right
  mouse button, and zooms with the wheel; **C** puts it back on the middle of the room.
- **Throw desk** takes two picks, the desk and where it lands; picking the desk again
  instead calls the throw off and goes back to Move.
- Keys in the game: **R** restarts the floor (not in Hardcore), **Escape** pauses,
  **F11** switches full screen.
- **Touch screens**: tap a cell to aim at it, then tap it again to confirm. Drag with one finger
  to pan, pinch to zoom. The phone's back button works as Escape.

## Menus, sounds and saved progress

- **Main menu** (`menu/main_menu.tscn`): Continue (the story, from the first floor not
  cleared yet), a page for each game mode, High scores, How to play, Settings, and Quit
  (not on a phone or in a browser). On the Story page,
  **Select floor** opens a floor once the one before it is cleared, and each cleared floor
  shows its fewest turns.
- **In a floor**: the Restart and Menu buttons at the top right. In Speedrun the menu also
  offers **Restart speedrun**: back to the first floor, with the clock and turns at zero.
- **Settings**: the language (English or Finnish, see Languages), full screen, the
  music and sound volumes, and **Share runs online** (see Online high scores).
- **High scores**: the ten best speedruns (fastest first) and hardcore runs (most floors,
  then fewest turns), each with the player's name, its turns and its date, plus the
  story's fewest turns on each floor and their total. A run that makes a table says its
  place when it ends and asks for a name (up to 16 characters); the name typed is saved
  at once and offered for the next run. A hardcore run that cleared no floor has no score.
  **This device / Online** switches the speedrun and hardcore tables to every player's 50
  best runs (see Online high scores); this device's runs are highlighted there.
- **Saved progress**: cleared floors, best turn counts, the mode records, the high scores,
  the last name typed, the runs not sent online yet and the settings are kept in
  `save.cfg` in the game's user folder (on Windows,
  `%APPDATA%\Godot\app_userdata\Kela-rotta`; on Linux,
  `~/.local/share/godot/app_userdata/Kela-rotta`; in the HTML version, the browser's own
  storage for that web address, which clearing the site's data clears). Settings > Reset
  progress clears the floors, the records and the high scores, and keeps the settings and
  the name.
  Floors are remembered by file name, so reordering the stage list keeps them; renaming
  a stage file forgets that floor's progress.
- **Sounds**: the files in `audio/`. Replace a `.wav` with your own under the same name.
  `music.wav` loops.

## Game modes

Each mode is a file in `modes/`. Double-click one to change it in the Inspector: its
title and text on the main menu, its floors, and its rules (each has a tooltip).

| Mode | Rules |
|---|---|
| **Story** (`story.tres`) | Every floor, with the story told before and after each one and Ritva to talk to. Being caught offers **Undo last turn**: the turn that lost is taken back. |
| **Speedrun** (`speedrun.tres`) | The floors listed in **Floors** (5), against a clock that stops only in the pause menu, which hides the board. A cleared floor goes straight on. Caught: **Restart floor** (the clock keeps running) or **Restart speedrun** (from the first floor, the clock back at zero). The fastest run is saved, and the ten fastest make the high scores. |
| **Hardcore** (`hardcore.tres`) | Every floor in one go. No restart and no undo: being caught ends the run, and the next one starts on floor 1. The most floors cleared in a run is saved, and the ten best runs make the high scores. |

**Floors** lists stage file names (`lobby` for `stages/lobby.tscn`) in the order they are
played. Left empty, the mode plays every floor of the stage list.

## Story mode

**The story.** 2060. Kela was sold to a private Owner in 2041 and has since taken over the
world. Nearly everyone lives on Kela's money, and the money carries the Kelarotta virus,
which slowly turns people into rats. Only the Owner's master key can switch the virus off,
and only Kela staff may go to the Owner's top floor; Kela hires one person a year.
Joona, already part rat, applies for that job to get a staff pass and reach the Owner.

The thread, floor by floor: the public elevator stops at floor 2, so Joona takes the stairs
to the **Mailroom** (3), where Ritva lets Joona into the mail elevator and points to the
archive. In the **Archive** (6) Joona finds the Owner's plan: the virus was put in Kela's
money on purpose, because rats don't vote. The job interview is in the **Manager's office**
(8); Joona passes and copies the papers in the **Copy room** (9). From the **Server room**
(10) Ritva sends the plan to every inbox in the world. In the **Hiring office** (11) Joona
signs and gets the staff pass, and on the **Top floor** (12) the Owner gives up and hands over
the master key. Joona switches the virus off, and the people vote on how to run Kela.

Everything the story needs is told in the **Before** and **After** lines: what Ritva says
when talked to is optional, so it holds only tips and color.

**The cast**: **Joona** (the player); **Ritva**, the mail carrier, 40 years at Kela and
almost 20 with a tail, Joona's ally, who knows the building and gives the useful hints; the
rivals (other job seekers), interns and managers; and **the Owner**, who put the virus in
Kela's money, on the Top floor.

The story is written in plain text, one file per floor: `story/floors/<stage>.tres`, named
like the stage (`lobby.tres` for `lobby.tscn`). Double-click it and edit in the Inspector:

- **Before**: told when the floor starts. The first floor's is the opening of the story.
- **Coworker**: what Ritva says when the player talks to Ritva on that floor.
- **After**: told when the floor is cleared. The last floor's is the ending.

Write one speech per line as `Name: what they say`. A line without a name is narration,
and must have no colon in it (the part before the colon would be read as a name). A line
starting with `#` is a note for the writers and is never shown. For example:

```
# Joona arrives at the office.
Kela's head office. Twelve floors of forms, and one job opening.
Joona: My application is in my paws.
Ritva: Good luck, dear. You'll need it.
```

The story is written in English; the Finnish of each line is in the Finnish translation
(see Languages), so a changed or new line needs its Finnish there too. The names are the
cast's English names, and the portrait beside each name comes from `story/cast.tres`: add a
name there with a picture to give a new character a face.

**Ritva**: paint the **Ritva, the ally** piece on a stage to put Ritva there to talk to.
It blocks the way like a desk. The player talks to Ritva by picking Ritva with Move from
the next cell, which takes no turn. Ritva is only on the board in Story mode. Put Ritva on
or right beside the route the player takes from the start, so talking costs no detour
(someone in a far corner is rarely reached alive).

**The Owner**: the last floor, `stages/boardroom.tscn` (the Top floor), has **The Owner**
piece: a rival with 5 motivation that calls in an intern each time it loses one. When it
gives up, every rival does and the floor is won. It can be painted on any stage.

## Languages

The game is written in English and can also be played in Finnish: **Settings > Language**.
It starts in English whatever the computer's language is, and remembers the choice.

The Finnish is in `localization/fi.po`, a translation file: each entry has the English
text as the game has it (`msgid`) and the Finnish shown in its place (`msgstr`). Edit it
with a PO editor such as Poedit (poedit.net) or with any text editor. Godot reads
it when the game starts (Project Settings > Localization lists it).

- **A new or changed text** (a card, a menu button, a line of the story, a floor's name)
  needs its entry in `fi.po`, with the English exactly as it is in the game. Until then
  the English is shown. The tests list every text without Finnish.
- **Card texts** (pieces and abilities) put each rule on a line of its own (`\n` in the
  code); the Finnish keeps the same lines.
- **Goals** (a stage's **Goal Name**, like `elevator`) have entries with
  `msgctxt "goal"`: the Finnish is the form for "go to", as in "Mene **hissille**."
- **Numbers**: a text with `%d`, `%s` and the like keeps them in its Finnish, in the
  same order (they can't be swapped). Texts that change with a count ("1 turn", "2 turns") have one Finnish
  form for one (`msgstr[0]`) and one for more (`msgstr[1]`).
- **Another language**: copy `fi.po` to, say, `sv.po`, change its `Language:` line and
  the `msgstr`s, add it in Project Settings > Localization, and add the language to
  `LANGUAGES` in `game/app.gd`.

For programmers: texts are shown with `tr("English")`, or `tr_n()` when they depend on a
count, and the English stays in the code. A text in quotes that must not be translated
(a file name, a key's name) gets the comment `# Not translated.` on its line, or the
tests ask for its Finnish.

## Online high scores

Every finished speedrun, and every hardcore run that cleared a floor, is sent to an online
table when its result window closes, under the name typed there (or the last name used).
Without the internet it waits in the save file and is sent the next time the main menu
opens. **Settings > Share runs online** turns sending off. The tables are kept in a free
**Firestore** database of Google Firebase, read and written by `game/online.gd` (the *Online*
autoload). Anyone can add a run, and nothing checks that it is real.

To set it up (once, about five minutes, free, no credit card):

1. On [console.firebase.google.com](https://console.firebase.google.com), sign in with a
   Google account and **Create a project** (any name, like *kela-rotta*). Google Analytics
   and Gemini are not needed.
2. In the project: **Build > Firestore Database > Create database**. Standard edition, the
   database ID `(default)`, a location near the players (like `europe-north1`, Finland),
   and **production mode**.
3. On the database's **Rules** tab, replace the rules with those in `firestore.rules` at
   the top of the repository, and **Publish**.
4. In **Project settings** (the gear), copy the **Project ID**, like `kela-rotta-1a2b3`,
   into `PROJECT_ID` at the top of `game/online.gd`. Export the game again.

With `PROJECT_ID` empty the game has no online high scores: nothing is sent, and the high
scores page and settings don't mention them. The free plan allows 50,000 reads and 20,000
new runs a day (a look at the online table reads 50); past that the online table stops
until the next day, and nothing is ever charged. To remove a run, delete its document in
the Firebase console (Firestore Database > Data).

## Build for Windows, Linux, Android and the web

Install the Godot 4.7.1 export templates (Editor > Manage Export Templates), then
**Project > Export**:

- **Windows Desktop** makes `build/Kela-rotta.exe`, one file with everything in it.
- **Linux** makes `build/Kela-rotta.x86_64`, likewise one file, for 64-bit PCs. Pack it in
  a `.tar.gz` to share it, so it keeps its permission to run.
- **Android** makes `build/Kela-rotta.apk` for phones and tablets (64-bit ARM, Android 7
  or later), shown in landscape. It needs the Android SDK and Java 17 or later: set their
  folders in Editor Settings > Export > Android. Godot signs a debug build with its own
  key. A release build needs your own key (a *keystore*), which must never go into the
  repository: make one with Java's `keytool` and give it to Godot through
  the environment variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `..._USER` and
  `..._PASSWORD`. Keep the keystore safe: updates to an installed game must be signed
  with the same key.
- **Web** makes the HTML version: `build/web/index.html` and the files beside it (the
  engine, `index.wasm`, is about 40 MB, or 10 MB if the host compresses it). Make the
  folder `build/web` first: Godot doesn't make it. Put all of them
  on a web host: zip the files (with `index.html` at the top of the zip) and upload it to
  itch.io as an HTML game, or use GitHub Pages or any host for plain files. The game
  must come from a web server: opening `index.html` from the disk doesn't work. To try it
  on your own computer, run `python3 -m http.server` in `build/web` and open
  `localhost:8000`. It is built without threads, so the host needs no special headers.
  In a browser there is no Quit button, F11 is the browser's own full screen, and
  Settings > Full screen fills the screen with the game until Escape.

## The Combat stages dock

Under the **Inspector**, on the right. It lists every stage in the order they are played.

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
   are floor; everything else is wall. A new stage starts as a 9 x 7 room of office
   carpet. The other floors (wood, break room tiles, server room panels, lobby stone,
   manager's carpet) only change the look.
4. **Place the pieces.** Select **Entities** and paint pieces the same way. The list on the
   left of the TileMap panel names each piece. You need exactly one **Player start**.
5. **Name it and set how to win.** Select the top node, **Arena**, and fill in the
   Inspector. **Title** is the floor's name in the menu and the game; left empty, the
   file name is used ("copy_room" is "Copy room"). Any one of these is enough to win:
   - **Goal Name**: if you placed a Goal. The game says "Reach the *name*."
   - **Queue Turns**: win by surviving this many turns (-1 = off).
   - **Defeat Enemies**: win when every rival has given up.
6. **Decorate** (optional). **Backdrop** is drawn under the floor (walls, windows),
   **Decor** over it (plants, water coolers). They don't affect the game. Every stage
   starts with an office back wall along the top of the 9 x 7 room; repaint or erase it
   on these two layers if your room has another shape. Big things (a window, a door) are
   several tiles: drag over the whole block in the palette, then click once to paint it.
   Things that hang on the wall go on **Backdrop**; things that stand on the floor go on
   **Decor**, so the wall shows behind them.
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

Open it from the dock (pencil) or from `stages/` in FileSystem, then paint, erase and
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
| Document: application / CV / ID card | Like the key card; named in the objective. |
| Ritva, the ally (story mode only) | Joona's ally, to talk to (see Story mode). Blocks the way. |
| The Owner (boss) | A rival with 5 motivation that calls in interns. When it gives up the floor is won. |

Players see a card explaining each piece the first time they meet it.

## Skins: change how a piece looks

Each kind of piece has a *skin* in `skins/` (`desk.tres`, `player.tres`, ...).

The pictures they use are in `art/pieces/`. They are pixel art drawn at the game's own
pixel size, the same as the rats in `kelarotta.png` and `kelarottaviholainen.png`: a cell
is 160 x 140 pixels, so one pixel of the picture is one pixel of the board.

1. Drag your image (PNG) from your computer into the FileSystem dock, e.g. into `art/`.
2. Double-click the skin, e.g. `skins/desk.tres`. It opens in the Inspector.
3. Drag the image from FileSystem onto the skin's **Texture** slot.
4. Adjust if needed: **Fit** scales it to a cell; leave it off for a picture drawn at
   the game's pixel size, like those in `art/pieces/`. **Scale** and **Offset** (pixels
   from the cell's center) fine-tune it: the pictures in `art/pieces/` use **Offset** to
   stand each piece on its cell.

The game, the cards, the How to play pages and the painting palette all update by themselves.
If the palette doesn't, use **Project > Tools > Combat: Redraw piece tiles**. Clear
**Texture** (right-click > Clear) to go back to the plain shape.

## Floor and decoration tiles

The floor and decor pictures are the sheets `art/floor_tiles.png` and
`art/decor_tiles.png`. Floor tiles are hexes of 160 x 140 pixels whose patterns run on
from one cell to the next. Decor tiles are 40 x 35 pixels, a quarter of the hex pattern,
so decor lines up with the cells. To add your own, double-click `tiles/floor_tiles.tres`
or `decor_tiles.tres`, and drag an image into the **TileSet** panel at the bottom. Don't
edit `piece_tiles.tres` or `tiles/pieces/`: those are drawn from the skins.

## The How to play pages

Shown before the first floor and from the **How to play** button.

- **Text**: open `intro/intro.tscn`, select a page's **Title** or **Text** in the
  Scene dock and edit **Text** in the Inspector.
- **Pictures**: each page shows a tiny live stage from `intro/boards/`. Edit those
  like any stage. On the page's **Board** node, **Ability** picks whose green cells show
  and **Rivals Warn** shows a coming dash.
- **New page**: duplicate a page node (Ctrl+D) under **Pages** and change it.

## Where things are

| Folder | What is in it |
|---|---|
| `stages/` | The stages, and `stage_list.tres` (their order). |
| `skins/` | One skin per kind of piece. |
| `art/` | The pictures: one per kind of piece, the floor and decor tile sheets, the title screen and the icon. |
| `tiles/` | The tile sets for floor, decoration and pieces. |
| `intro/` | The How to play pages and their boards. |
| `menu/` | The main menu (the game's first scene), the dialogs and the menus' look (`theme.tres`). |
| `game/` | The game: plays the floors of a mode, with restart and pause. `app.gd` (the *App* autoload) plays music and sounds and keeps the settings; `save_data.gd` saves the progress and records; `online.gd` (the *Online* autoload) sends and reads the online high scores; `game_mode.gd` is what a mode file holds. |
| `modes/` | The game modes: Story, Speedrun, Hardcore. |
| `story/` | The story: one file of dialogue per floor in `floors/`, the cast's portraits, and the dialogue box. |
| `localization/` | The Finnish translation, `fi.po` (see Languages). |
| `audio/` | The music and sound effects. |
| `arena/` | The rules and the scene every stage is built on (`arena.tscn`). |
| `entities/` | The code of every piece and the rat's abilities. |
| `cards/` | The cards that explain pieces and abilities. |
| `tests/`, `tools/` | Automated tests; the tool that draws piece tiles. |
| `addons/combat_stage_tools/` | The editor tools: the dock, this guide, stage checks. |

## For programmers: add a new kind of piece

1. Make its class in `entities/`.
2. Add it at the **end** of `Kinds.ALL` in `entities/kinds.gd`, with its palette name.
   Stages refer to pieces by their place in that list, so never reorder it.
3. Right-click `skins/` > Create New > Resource > PieceSkin, save as `<kind>.tres`.
4. **Project > Tools > Combat: Redraw piece tiles**.

Run the tests: `godot --headless --path Project --script res://tests/arena_test.gd`.
They also check that every stage can be won.
