extends Node

# What lasts for the whole run of the game, across scenes: the settings, the language, the
# music and the sound effects, the full screen key (F11), the phone's back button, and the
# mode and floor the game scene starts with. It is an autoload, so any script can call
# App.sound("step").
#
# The texts are written in English, the game's own language, and translated with tr(): the
# Finnish is in localization/fi.po (see GUIDE.md, "Languages"). The game starts in English
# whatever the system's language is; the settings change it.

# A setting changed, perhaps by a key (F11) rather than in the settings.
signal settings_changed
# The language changed: texts already shown are put together again in the new one.
signal language_changed

# The languages the game can be played in: each locale code with its name in that language,
# which is not translated.
const LANGUAGES: Dictionary[String, String] = {
	"en": "English", # Not translated.
	"fi": "Suomi", # Not translated.
}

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
# The least height of a button on a touch screen.
const TOUCH_BUTTON_HEIGHT := 56.0
# How many sound effects can play at once.
const VOICES := 8
const GAME_SCENE := "res://game/game.tscn"
const MENU_SCENE := "res://menu/main_menu.tscn"
const MODES: Dictionary[String, GameMode] = {
	"story": preload("res://modes/story.tres"),
	"speedrun": preload("res://modes/speedrun.tres"),
	"hardcore": preload("res://modes/hardcore.tres"),
}

# The mode the game scene plays, and the floor it starts on (an index into the mode's floors).
var mode: GameMode = MODES.story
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
	# A browser lets a page go full screen only right after a click or a key, so a browser
	# game starts in its window whatever was saved.
	if is_web():
		SaveData.fullscreen = false
		get_tree().root.size_changed.connect(notice_fullscreen)
	apply_language()
	apply_settings()
	if not is_silent():
		music.play()
	get_tree().node_added.connect(_on_node_added)


# Puts the saved settings into effect.
func apply_settings() -> void:
	music.volume_db = volume_db(SaveData.music_volume)
	music.stream_paused = SaveData.music_volume <= 0.0
	if DisplayServer.get_name() != "headless" and not is_mobile() and SaveData.fullscreen != is_fullscreen():
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if SaveData.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		DisplayServer.window_set_mode(mode)
	settings_changed.emit()


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


# In a browser, Escape leaves full screen without asking the game, and the browser may refuse
# to go full screen. Once the page has changed size (or not), the setting shows what it is.
func notice_fullscreen() -> void:
	if SaveData.fullscreen != is_fullscreen():
		SaveData.fullscreen = is_fullscreen()
		settings_changed.emit()


# The saved language, or English if the saved one isn't known.
func apply_language() -> void:
	if not LANGUAGES.has(SaveData.language):
		SaveData.language = "en"
	TranslationServer.set_locale(SaveData.language)


func set_language(code: String) -> void:
	if code == SaveData.language or not LANGUAGES.has(code):
		return
	SaveData.language = code
	SaveData.save()
	apply_language()
	language_changed.emit()
	settings_changed.emit()


func set_fullscreen(on: bool) -> void:
	SaveData.fullscreen = on
	SaveData.save()
	apply_settings()
	if is_web():
		get_tree().create_timer(1.0).timeout.connect(notice_fullscreen)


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


# Every button clicks, and on a touch screen it is tall enough to tap.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(sound.bind("click"))
	if node is Button and has_touch():
		node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, TOUCH_BUTTON_HEIGHT)


func _unhandled_input(event: InputEvent) -> void:
	# In a browser F11 is the browser's own full screen, and the page fills it anyway.
	if event.is_action_pressed("toggle_fullscreen") and not is_mobile() and not is_web():
		set_fullscreen(not SaveData.fullscreen)
		get_viewport().set_input_as_handled()


# The phone's back button works as Escape: it closes a window, pauses, or goes back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		for pressed in [true, false]:
			var back := InputEventAction.new()
			back.action = "ui_cancel"
			back.pressed = pressed
			Input.parse_input_event(back)


# On a phone or tablet, as an app or in a browser: no window to make full screen and no
# keyboard to name keys of.
static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


# In a browser, as the HTML version.
static func is_web() -> bool:
	return OS.has_feature("web")


# A Quit button closes the game. A phone has its own buttons for that, and a browser page is
# closed with its tab.
static func can_quit() -> bool:
	return not is_mobile() and not is_web()


# A touch screen is there: buttons are made bigger to be easy to tap.
static func has_touch() -> bool:
	return DisplayServer.is_touchscreen_available()


# ---- Going between the menu and the game ----

func play(chosen: GameMode, floor_index := 0) -> void:
	mode = chosen
	start_floor = floor_index
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)


func open_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
