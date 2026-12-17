class_name Ability
extends RefCounted

# Something the player can do on a turn, chosen with a number key or its button. The player
# picks one or more cells for it, then it is used. Player.abilities lists them.

var title: String
# What it does, in words for the player, in English (card() translates it). A %d in it is
# the cooldown.
var description: String
# Turns it can't be used after using it; 0 for none.
var cooldown: int
var turns_until_ready := 0
# One entry per cell the player picks, in order: how near to and how far from the player the
# cell may be, and the prompt shown while picking it.
var min_reaches: Array[int]
var reaches: Array[int]
var prompts: Array[String]
# Its picks must lie on one of the six straight lines from the player.
var straight: bool
# func(picked: Array[Vector2i], cell: Vector2i) -> bool: may `cell` be the next pick, after
# the cells picked so far?
var can_pick: Callable
# Another ability that takes over when the first pick suits it and not this one, if it is
# ready. Move uses it so that picking a desk next to the player starts Throw desk.
var hands_over_to: Ability
# func(picked: Array[Vector2i]): does it, once every cell is picked.
var use: Callable


func _init(a_title: String, a_description: String, a_cooldown: int, a_min_reaches: Array[int], a_reaches: Array[int], a_prompts: Array[String], a_can_pick: Callable, a_use: Callable, a_straight := false, a_hands_over_to: Ability = null) -> void:
	title = a_title
	description = a_description
	cooldown = a_cooldown
	min_reaches = a_min_reaches
	reaches = a_reaches
	prompts = a_prompts
	can_pick = a_can_pick
	use = a_use
	straight = a_straight
	hands_over_to = a_hands_over_to


# Its title in the player's language. `title` stays the English, which the code goes by.
func shown_title() -> String:
	return tr(title)


# The prompt while picking the next cell, in the player's language.
func prompt(picked: int) -> String:
	return tr(prompts[picked]) if prompts[picked] != "" else ""


# The description may hold a %d for the cooldown.
func card() -> Card:
	var text := tr(description)
	return Card.new(shown_title(), text % cooldown if "%d" in text else text)
