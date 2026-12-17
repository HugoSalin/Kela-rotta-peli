class_name SaveData
extends RefCounted

# What the game remembers between runs: which floors the player has cleared in story mode
# and in how few turns, the speedrun and hardcore records, whether the How to play pages
# were seen, and the settings (the language among them). It is kept in one file
# in the player's user folder (see `path`), read on first use and written on every change.
#
# Floors are remembered by their scene's path, so reordering the stage list keeps them.

const PATH := "user://save.cfg"

# Where the file is. The tests point it elsewhere so they don't touch the player's file.
static var path := PATH
static var loaded := false
# The best (fewest) turns for each cleared floor, by the stage's scene path.
static var best_turns: Dictionary[String, int] = {}
static var intro_seen := false
# The fastest speedrun, in seconds; 0 if none was finished.
static var speedrun_best := 0.0
# The most floors cleared in one hardcore run, and how many runs cleared every floor.
static var hardcore_best := 0
static var hardcore_wins := 0
static var fullscreen := false
# 0 is silent, 1 is full.
static var music_volume := 0.6
static var sound_volume := 0.8
# The language of the game's texts, as a locale code: "en" or "fi" (see App.LANGUAGES).
static var language := "en"


static func ensure_loaded() -> void:
	if loaded:
		return
	loaded = true
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	best_turns.clear()
	if file.has_section("best_turns"):
		for stage in file.get_section_keys("best_turns"):
			best_turns[stage] = int(file.get_value("best_turns", stage))
	intro_seen = file.get_value("progress", "intro_seen", false)
	speedrun_best = file.get_value("records", "speedrun_best", 0.0)
	hardcore_best = file.get_value("records", "hardcore_best", 0)
	hardcore_wins = file.get_value("records", "hardcore_wins", 0)
	fullscreen = file.get_value("settings", "fullscreen", false)
	music_volume = file.get_value("settings", "music_volume", music_volume)
	sound_volume = file.get_value("settings", "sound_volume", sound_volume)
	language = file.get_value("settings", "language", language)


static func save() -> void:
	ensure_loaded()
	var file := ConfigFile.new()
	for stage in best_turns:
		file.set_value("best_turns", stage, best_turns[stage])
	file.set_value("progress", "intro_seen", intro_seen)
	file.set_value("records", "speedrun_best", speedrun_best)
	file.set_value("records", "hardcore_best", hardcore_best)
	file.set_value("records", "hardcore_wins", hardcore_wins)
	file.set_value("settings", "fullscreen", fullscreen)
	file.set_value("settings", "music_volume", music_volume)
	file.set_value("settings", "sound_volume", sound_volume)
	file.set_value("settings", "language", language)
	file.save(path)


# Forgets the cleared floors, the records and the How to play pages; keeps the settings.
static func reset_progress() -> void:
	ensure_loaded()
	best_turns.clear()
	intro_seen = false
	speedrun_best = 0.0
	hardcore_best = 0
	hardcore_wins = 0
	save()


# Reads the file again from `path`, as on a fresh start. For the tests. (Not named reload:
# SaveData.reload() would reload the script itself, putting `path` back to the default.)
static func read_again() -> void:
	loaded = false
	best_turns.clear()
	intro_seen = false
	speedrun_best = 0.0
	hardcore_best = 0
	hardcore_wins = 0
	fullscreen = false
	music_volume = 0.6
	sound_volume = 0.8
	language = "en"
	ensure_loaded()


# ---- Floors ----

static func is_cleared(stage: PackedScene) -> bool:
	ensure_loaded()
	return best_turns.has(stage.resource_path)


# The fewest turns the floor was cleared in; 0 if it wasn't.
static func best(stage: PackedScene) -> int:
	ensure_loaded()
	return best_turns.get(stage.resource_path, 0)


# Remembers a cleared floor. True if it is a new best.
static func record_clear(stage: PackedScene, turns: int) -> bool:
	ensure_loaded()
	var old := best(stage)
	var better := old == 0 or turns < old
	if better:
		best_turns[stage.resource_path] = turns
		save()
	return better


# A floor can be played once the one before it in the list is cleared. The first floor
# always can, and so can a cleared one.
static func is_unlocked(stages: Array[PackedScene], index: int) -> bool:
	return index == 0 or is_cleared(stages[index]) or is_cleared(stages[index - 1])


# The floor to continue from: the first one that can be played and isn't cleared yet.
# -1 if every floor is cleared.
static func next_floor(stages: Array[PackedScene]) -> int:
	for index in stages.size():
		if is_unlocked(stages, index) and not is_cleared(stages[index]):
			return index
	return -1


static func cleared_count(stages: Array[PackedScene]) -> int:
	return stages.filter(func(stage): return is_cleared(stage)).size()


# ---- Records ----

# Remembers a finished speedrun. True if it is the fastest yet.
static func record_speedrun(seconds: float) -> bool:
	ensure_loaded()
	var better := speedrun_best == 0.0 or seconds < speedrun_best
	if better:
		speedrun_best = seconds
		save()
	return better


# Remembers how many floors a hardcore run cleared, and whether it cleared them all. True if
# it is the most yet.
static func record_hardcore(cleared: int, won: bool) -> bool:
	ensure_loaded()
	var better := cleared > hardcore_best
	hardcore_best = maxi(hardcore_best, cleared)
	if won:
		hardcore_wins += 1
	save()
	return better


# Seconds as a clock: "1:05.37".
static func clock(seconds: float) -> String:
	var hundredths := int(round(seconds * 100.0))
	return "%d:%02d.%02d" % [hundredths / 6000, hundredths / 100 % 60, hundredths % 100]
