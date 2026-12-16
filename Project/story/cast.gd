class_name Cast
extends Resource

# Who speaks in the story: each name as the dialogues write it, with the picture shown
# beside what they say. Kept in story/cast.tres. A name not listed here speaks without one.

const PATH := "res://story/cast.tres"

@export var portraits: Dictionary[String, Texture2D] = {}


static func load_cast() -> Cast:
	return load(PATH)
