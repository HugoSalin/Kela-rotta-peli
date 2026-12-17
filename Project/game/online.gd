extends Node

# The online high scores (the *Online* autoload): every player's finished speedruns and
# hardcore runs, kept in a free Firestore database of Google Firebase and read through its web
# API. GUIDE.md (Online high scores) tells how to make the database and what to put in
# PROJECT_ID. With PROJECT_ID empty there are no online high scores: nothing is sent, and the
# high scores page shows this device's only.
#
# A finished run is sent once its result window closes, under the name typed there. If the
# internet can't be reached it waits in the save file (SaveData.online_unsent) and is sent
# the next time the main menu opens. The player can turn sending off in the settings.
#
# Each run is a document in the collection named like its table ("speedrun" or "hardcore"),
# under an id made on this device, so a run sent twice is still stored once. Its fields are
# the score's (name, floors, turns, seconds, date) and "rank": a number that puts the best
# run first when sorted from low to high.

# The Firebase project's id, as in its Project settings, like "kela-rotta-12345".
const PROJECT_ID := "kelarotta-9d868"
# How many runs the online table shows.
const SHOWN := 50
const TIMEOUT := 10.0

# The project used; the tests change it.
var project := PROJECT_ID
# How a request is made: (url, method, body) -> {"code": the HTTP status, 0 if the server
# couldn't be reached; "body": the reply}. A coroutine. The tests put a fake one here.
var transport: Callable = http
var sending := false


func _init() -> void:
	# Results still arrive while the game is paused, as it is behind every window.
	process_mode = Node.PROCESS_MODE_ALWAYS


# Whether this version of the game has online high scores.
func available() -> bool:
	return project != ""


# Sends a finished run, or keeps it to send later. `score` is as SaveData.score_of() makes
# it. Runs aren't sent if the player turned sending off.
func send(table: String, score: Dictionary) -> void:
	if not available() or not SaveData.share_online:
		return
	SaveData.ensure_loaded()
	var run := score.duplicate()
	run.id = new_id()
	SaveData.online_unsent.append({"table": table, "score": run})
	SaveData.save()
	# Later: this may be called as the game quits, and then the run waits for the next start.
	send_unsent.call_deferred()


# Sends the runs not sent yet, oldest first, and stops at the first one the server can't be
# reached for. A run the server refuses (it would refuse it again) is dropped.
func send_unsent() -> void:
	if not available() or not SaveData.share_online or sending:
		return
	sending = true
	SaveData.ensure_loaded()
	while not SaveData.online_unsent.is_empty():
		var next: Dictionary = SaveData.online_unsent[0]
		var url := "%s/%s?documentId=%s" % [documents_url(), next.table, next.score.id]
		var reply: Dictionary = await transport.call(url, HTTPClient.METHOD_POST, JSON.stringify(document_of(next.table, next.score)))
		if reply.code == 0 or reply.code == 429 or reply.code >= 500:
			break
		if not SaveData.online_unsent.is_empty() and is_same(SaveData.online_unsent[0], next):
			SaveData.online_unsent.remove_at(0)
		# 409: it was stored already, by an earlier try whose reply was lost.
		if reply.code < 300 or reply.code == 409:
			SaveData.online_mine.append(next.score.id)
			SaveData.online_mine = SaveData.online_mine.slice(-SaveData.ONLINE_MINE)
		SaveData.save()
	sending = false


# The best runs of a table, best first, each a score with its "id"; null if the server
# couldn't be reached or answered with an error.
func best(table: String) -> Variant:
	if not available():
		return null
	var query := {"structuredQuery": {
		"from": [{"collectionId": table}],
		"orderBy": [{"field": {"fieldPath": "rank"}, "direction": "ASCENDING"}],
		"limit": SHOWN,
	}}
	var reply: Dictionary = await transport.call(documents_url() + ":runQuery", HTTPClient.METHOD_POST, JSON.stringify(query))
	if reply.code != 200:
		return null
	var results = JSON.parse_string(reply.body)
	if not results is Array:
		return null
	var list := []
	for result in results:
		if result is Dictionary and result.has("document"):
			var score := score_of(result.document)
			if not score.is_empty():
				list.append(score)
	return list


# Whether a run was sent from this device.
func is_mine(score: Dictionary) -> bool:
	return SaveData.online_mine.has(score.get("id", ""))


func documents_url() -> String:
	return "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents" % project


# ---- Documents ----

# The number a run is sorted by, low to high: a speedrun's time; for a hardcore run, more
# floors first, then fewer turns.
static func rank_of(table: String, score: Dictionary) -> float:
	if table == SaveData.SPEEDRUN:
		return score.seconds
	return (1000 - score.floors) * 100000 + mini(SaveData.known_turns(score), 99999)


static func document_of(table: String, score: Dictionary) -> Dictionary:
	return {"fields": {
		"name": {"stringValue": score.name},
		"floors": {"integerValue": str(score.floors)},
		"turns": {"integerValue": str(score.turns)},
		"seconds": {"doubleValue": score.seconds},
		"date": {"stringValue": score.date},
		"rank": {"doubleValue": rank_of(table, score)},
	}}


# A score from a stored document; empty if a field is missing or of the wrong kind.
static func score_of(document: Dictionary) -> Dictionary:
	var fields: Dictionary = document.get("fields", {})
	var player = value_of(fields.get("name"))
	var floors = value_of(fields.get("floors"))
	var turns = value_of(fields.get("turns"))
	var seconds = value_of(fields.get("seconds"))
	var date = value_of(fields.get("date"))
	if not (player is String and floors is int and turns is int and (seconds is float or seconds is int) and date is String):
		return {}
	var score := SaveData.score_of(SaveData.clean_name(player), floors, turns, float(seconds), date.left(10))
	score.id = str(document.get("name", "")).get_file()
	return score


# A Firestore value as a GDScript one: a string, an int or a float; null for anything else.
static func value_of(value) -> Variant:
	if not value is Dictionary:
		return null
	if value.has("stringValue"):
		return str(value.stringValue)
	if value.has("integerValue"):
		return int(value.integerValue)
	if value.has("doubleValue"):
		return float(value.doubleValue)
	return null


# 20 letters and digits, like Firestore's own ids.
static func new_id() -> String:
	const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	var random := RandomNumberGenerator.new()
	var id := ""
	for i in 20:
		id += LETTERS[random.randi_range(0, LETTERS.length() - 1)]
	return id


# ---- The internet ----

func http(url: String, method: HTTPClient.Method, body: String) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	# A browser unzips the reply itself, and unzipping it again fails.
	request.accept_gzip = not OS.has_feature("web")
	add_child(request)
	var failed := {"code": 0, "body": ""}
	var headers := ["Content-Type: application/json"] # Not translated: an HTTP header.
	if request.request(url, headers, method, body) != OK:
		request.queue_free()
		return failed
	var response: Array = await request.request_completed
	request.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS:
		return failed
	return {"code": response[1], "body": response[3].get_string_from_utf8()}
