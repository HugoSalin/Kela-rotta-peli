class_name GameMode
extends Resource

# One way to play the floors. The main menu picks a mode (App.mode) and the game scene
# follows its rules. Each mode is a file in modes/: story.tres, speedrun.tres and
# hardcore.tres.

## Its key in the save file.
@export var id := ""
@export var title := ""
## What the main menu says about it.
@export_multiline var description := ""
## The floors it plays, in order, by the stage's file name ("lobby" for lobby.tscn). Empty:
## every floor the stage list turns on, in its order.
@export var floors: Array[String] = []
## The floors' story is told before and after each floor, and the coworkers are on the
## board to talk to (see FloorStory).
@export var story := false
## A clock runs from the start of the first floor to the end of the last, and the fastest
## run is remembered. A cleared floor goes straight on to the next.
@export var timed := false
## Being caught offers to take the losing turn back.
@export var can_take_back := false
## The floor can be started again: the Restart button and R.
@export var can_restart := true
## Being caught ends the run: the next one starts from the first floor.
@export var loss_ends_run := false
## The player can pick the floor to start from, among those cleared or next to clear.
@export var floor_select := false
## Before a floor, the cards of the pieces the player hasn't met yet are shown.
@export var introduces_pieces := true


# The floors it plays, in order. A floor named in `floors` that is not in the stage list,
# or that the stage list turns off, is left out.
func stages() -> Array[PackedScene]:
	var playable := StageList.load_list().playable()
	if floors.is_empty():
		return playable
	var result: Array[PackedScene] = []
	for name in floors:
		for stage in playable:
			if stage.resource_path.get_file().get_basename() == name:
				result.append(stage)
	return result
