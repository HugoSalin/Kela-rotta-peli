extends Node

# A stand-in for the real game: plays the stages one after another. Winning a stage moves
# on to the next; losing starts the same stage again. The stages and their order come from
# combat/stages/stage_list.tres, which the Combat stages dock edits. The How to play pages
# come first, and its button opens them again at any time.
# Later the platformer will start each combat itself, and this scene can go.

const INTRO := preload("res://combat/intro/intro.tscn")

@onready var floor_label: Label = $Hud/FloorLabel

# Seconds between the end of a combat and the next one.
var pause := 1.5
var stages := StageList.load_list().playable()
# Which of `stages` is being played.
var stage := 0
var arena: Arena
# Whether the How to play pages open before the first floor.
var show_intro := true


func _ready() -> void:
	$Hud/HowToPlayButton.pressed.connect(open_intro)
	if stages.is_empty():
		floor_label.text = "No stage is turned on in the stage list."
		return
	if show_intro:
		await open_intro().closed
	start_stage()


func open_intro() -> Intro:
	var intro: Intro = INTRO.instantiate()
	add_child(intro)
	return intro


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
