class_name SaveData
extends RefCounted

# What the game remembers between runs: which floors the player has cleared in story mode
# and in how few turns, the speedrun and hardcore records and high scores, the runs still to
# be sent online, whether the How to play pages were seen, and the settings (the language
# among them). It is kept in one file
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

# ---- High scores ----
# The best finished speedruns and hardcore runs, best first, at most HIGH_SCORES of each.
# Each score is a dictionary: "name" (who played), "seconds" (the run's time; speedruns
# only), "floors" (floors cleared), "turns" (turns taken on them, -1 if not known) and
# "date" ("2026-12-17").
const HIGH_SCORES := 10
const SPEEDRUN := "speedrun"
const HARDCORE := "hardcore"
const NAME_LENGTH := 16
const DEFAULT_NAME := "Joona" # The hero's name: not translated.
static var high_scores: Dictionary[String, Array] = {SPEEDRUN: [], HARDCORE: []}
# The name the last high score was saved under, offered for the next one.
static var player_name := DEFAULT_NAME

# ---- Online high scores (see the Online autoload) ----
# Whether finished runs are sent to the online high scores.
static var share_online := true
# Finished runs not sent yet, oldest first: each is {"table": SPEEDRUN or HARDCORE, "score":
# a score with an "id" added}. They are sent when the game can reach the internet.
static var online_unsent: Array = []
# The ids of the runs sent from this device, newest last, so the online table can show them.
const ONLINE_MINE := 100
static var online_mine: Array = []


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
	player_name = file.get_value("settings", "player_name", player_name)
	for table in high_scores:
		high_scores[table] = file.get_value("high_scores", table, [])
	share_online = file.get_value("online", "share", share_online)
	online_unsent = file.get_value("online", "unsent", [])
	online_mine = file.get_value("online", "mine", [])
	carry_over_records()


# Saves from before the high scores have records but no tables: each record becomes the
# first score of its table, under the default name, with its turns not known.
static func carry_over_records() -> void:
	if high_scores[SPEEDRUN].is_empty() and speedrun_best > 0.0:
		high_scores[SPEEDRUN].append(score_of(DEFAULT_NAME, 0, -1, speedrun_best, ""))
	if high_scores[HARDCORE].is_empty() and hardcore_best > 0:
		high_scores[HARDCORE].append(score_of(DEFAULT_NAME, hardcore_best, -1, 0.0, ""))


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
	file.set_value("settings", "player_name", player_name)
	for table in high_scores:
		file.set_value("high_scores", table, high_scores[table])
	file.set_value("online", "share", share_online)
	file.set_value("online", "unsent", online_unsent)
	file.set_value("online", "mine", online_mine)
	file.save(path)


# Forgets the cleared floors, the records, the high scores and the How to play pages; keeps
# the settings, and the runs still to be sent online.
static func reset_progress() -> void:
	ensure_loaded()
	best_turns.clear()
	intro_seen = false
	speedrun_best = 0.0
	hardcore_best = 0
	hardcore_wins = 0
	for table in high_scores:
		high_scores[table] = []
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
	player_name = DEFAULT_NAME
	for table in high_scores:
		high_scores[table] = []
	share_online = true
	online_unsent = []
	online_mine = []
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


# ---- High scores ----

static func score_of(player: String, floors: int, turns: int, seconds: float, date: String) -> Dictionary:
	return {"name": player, "floors": floors, "turns": turns, "seconds": seconds, "date": date}


static func scores(table: String) -> Array:
	ensure_loaded()
	return high_scores[table]


# Adds a finished speedrun under the last name used. Its place in the table counting from
# 0, or -1 if it isn't fast enough to be in it.
static func add_speedrun_score(seconds: float, floors: int, turns: int) -> int:
	return add_score(SPEEDRUN, score_of(player_name, floors, turns, seconds, today()))


# Adds a hardcore run that cleared at least one floor. Its place, or -1 (see above).
static func add_hardcore_score(floors: int, turns: int) -> int:
	if floors <= 0:
		return -1
	return add_score(HARDCORE, score_of(player_name, floors, turns, 0.0, today()))


# A new score goes below the scores it ties with: the first to reach it keeps the place.
static func add_score(table: String, score: Dictionary) -> int:
	var list := scores(table)
	var place := list.size()
	for index in list.size():
		if beats(table, score, list[index]):
			place = index
			break
	if place >= HIGH_SCORES:
		return -1
	list.insert(place, score)
	list.resize(mini(list.size(), HIGH_SCORES))
	save()
	return place


# Whether a score ranks above another: a faster speedrun; a hardcore run with more floors,
# or as many in fewer turns (unknown turns count as the most).
static func beats(table: String, score: Dictionary, other: Dictionary) -> bool:
	if table == SPEEDRUN:
		return score.seconds < other.seconds
	if score.floors != other.floors:
		return score.floors > other.floors
	return known_turns(score) < known_turns(other)


static func known_turns(score: Dictionary) -> int:
	return score.turns if score.turns >= 0 else 1 << 30


# Names a score, and remembers the name for the next one. An empty name is the default one.
static func rename_score(table: String, place: int, player: String) -> void:
	player = clean_name(player)
	var list := scores(table)
	if place < 0 or place >= list.size():
		return
	list[place].name = player
	player_name = player
	save()


static func clean_name(player: String) -> String:
	player = player.replace("\n", " ").strip_edges().left(NAME_LENGTH).strip_edges()
	return player if player != "" else DEFAULT_NAME


static func today() -> String:
	return Time.get_date_string_from_system()


# Seconds as a clock: "1:05.37".
static func clock(seconds: float) -> String:
	var hundredths := int(round(seconds * 100.0))
	return "%d:%02d.%02d" % [hundredths / 6000, hundredths / 100 % 60, hundredths % 100]
