extends Node

# A stand-in for the real game: plays the stages one after another. Winning a stage moves
# on to the next; losing starts the same stage again. The stages and their order come from
# combat/stages/stage_list.tres, which the Combat stages dock edits.
# Later the platformer will start each combat itself, and this scene can go.

@onready var floor_label: Label = $Hud/FloorLabel

# Seconds between the end of a combat and the next one.
var pause := 1.5
var stages := StageList.load_list().playable()
# Which of `stages` is being played.
var stage := 0
var arena: Arena


func _ready() -> void:
	if stages.is_empty():
		floor_label.text = "No stage is turned on in the stage list."
		return
	start_stage()


func start_stage() -> void:
	if arena:
		arena.queue_free()
	arena = stages[stage].instantiate()
	arena.combat_finished.connect(_on_combat_finished)
	add_child(arena)
	floor_label.text = "Floor %d of %d" % [stage + 1, stages.size()]


func _on_combat_finished(won: bool) -> void:
	await get_tree().create_timer(pause).timeout
	if won and stage == stages.size() - 1:
		floor_label.text = "You got the job."
		return
	if won:
		stage += 1
	start_stage()
