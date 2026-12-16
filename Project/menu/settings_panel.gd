class_name SettingsPanel
extends GridContainer

# The settings: full screen (not on a phone), music and sound volume. Each change takes effect and is saved
# at once (see App and SaveData). The main menu and the pause menu show it in a Dialog.


var fullscreen: CheckButton


func _init() -> void:
	columns = 2
	add_theme_constant_override("h_separation", 16)
	add_theme_constant_override("v_separation", 12)
	fullscreen = CheckButton.new()
	fullscreen.button_pressed = SaveData.fullscreen
	fullscreen.toggled.connect(App.set_fullscreen)
	App.settings_changed.connect(show_fullscreen)
	# A phone has no window to make full screen.
	if not App.is_mobile():
		add_row("Full screen (F11)", fullscreen)
	add_row("Music", slider(SaveData.music_volume, App.set_music_volume))
	var sounds := slider(SaveData.sound_volume, App.set_sound_volume)
	# Letting go of the slider plays a sound at the new volume.
	sounds.drag_ended.connect(func(_changed): App.sound("pickup"))
	add_row("Sounds", sounds)


# F11 changes full screen while the settings are open, too.
func show_fullscreen() -> void:
	fullscreen.set_pressed_no_signal(SaveData.fullscreen)


func add_row(text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(control)


func slider(value: float, on_changed: Callable) -> HSlider:
	var result := HSlider.new()
	result.min_value = 0.0
	result.max_value = 1.0
	result.step = 0.05
	result.value = value
	result.custom_minimum_size = Vector2(180, 28)
	result.value_changed.connect(on_changed)
	return result
