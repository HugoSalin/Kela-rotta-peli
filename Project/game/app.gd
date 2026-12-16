extends Node

# What lasts for the whole run of the game, across scenes: the settings, the music and the
# sound effects, the full screen key (F11), and which floor the game scene starts on.
# It is an autoload, so any script can call App.sound("step").

# A setting changed, perhaps by a key (F11) rather than in the settings.
signal settings_changed

const MUSIC := preload("res://audio/music.wav")
# The sound effects, by name. Each is audio/<name>.wav.
const SOUNDS: Dictionary[String, AudioStream] = {
	"step": preload("res://audio/step.wav"),
	"bump": preload("res://audio/bump.wav"),
	"shove": preload("res://audio/shove.wav"),
	"paper": preload("res://audio/paper.wav"),
	"desk": preload("res://audio/desk.wav"),
	"dash": preload("res://audio/dash.wav"),
	"stun": preload("res://audio/stun.wav"),
	"give_up": preload("res://audio/give_up.wav"),
	"caught": preload("res://audio/caught.wav"),
	"cleared": preload("res://audio/cleared.wav"),
	"victory": preload("res://audio/victory.wav"),
	"click": preload("res://audio/click.wav"),
	"pickup": preload("res://audio/pickup.wav"),
	"elevator": preload("res://audio/elevator.wav"),
}
# How many sound effects can play at once.
const VOICES := 8
const GAME_SCENE := "res://game/game.tscn"
const MENU_SCENE := "res://menu/main_menu.tscn"

# The floor (an index into the playable stages) the game scene starts on.
var start_floor := 0

var music: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
# When every voice is busy, the next sound takes over the voices in turn, starting with this one.
var next_voice := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveData.ensure_loaded()
	music = AudioStreamPlayer.new()
	music.stream = MUSIC
	music.finished.connect(music.play)
	add_child(music)
	for index in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	apply_settings()
	if not is_silent():
		music.play()
	# Every button in the game clicks.
	get_tree().node_added.connect(_on_node_added)


# Puts the saved settings into effect.
func apply_settings() -> void:
	music.volume_db = volume_db(SaveData.music_volume)
	music.stream_paused = SaveData.music_volume <= 0.0
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if SaveData.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	settings_changed.emit()


func set_fullscreen(on: bool) -> void:
	SaveData.fullscreen = on
	SaveData.save()
	apply_settings()


func set_music_volume(volume: float) -> void:
	SaveData.music_volume = volume
	SaveData.save()
	apply_settings()


func set_sound_volume(volume: float) -> void:
	SaveData.sound_volume = volume
	SaveData.save()


# Plays a sound effect by name, a little higher or lower each time if `vary` is above 0.
func sound(sound_name: String, vary := 0.0) -> void:
	if is_silent() or SaveData.sound_volume <= 0.0 or not SOUNDS.has(sound_name):
		return
	var voice := free_voice()
	voice.stream = SOUNDS[sound_name]
	voice.volume_db = volume_db(SaveData.sound_volume)
	voice.pitch_scale = 1.0 + randf_range(-vary, vary)
	voice.play()


# Without a window (as the tests run) nothing is played: sounds still playing when such a
# run quits are reported as leaks.
static func is_silent() -> bool:
	return DisplayServer.get_name() == "headless"


func free_voice() -> AudioStreamPlayer:
	for voice in voices:
		if not voice.playing:
			return voice
	next_voice = (next_voice + 1) % voices.size()
	return voices[next_voice]


# A setting from 0 to 1 as decibels. The curve makes the middle of a slider sound like half.
static func volume_db(volume: float) -> float:
	return linear_to_db(pow(volume, 2.0)) if volume > 0.0 else -80.0


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(sound.bind("click"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		set_fullscreen(not SaveData.fullscreen)
		get_viewport().set_input_as_handled()


# ---- Going between the menu and the game ----

func play_floor(index: int) -> void:
	start_floor = index
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)


func open_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
