class_name SettingsPanel
extends GridContainer

# The settings: the language, full screen (not on a phone), music and sound volume, and
# whether runs are sent to the online high scores (if the game has them). Each
# change takes effect and is saved at once (see App and SaveData). The main menu and the
# pause menu show it in a Dialog.


var fullscreen: CheckButton


func _init() -> void:
	columns = 2
	add_theme_constant_override("h_separation", 16)
	add_theme_constant_override("v_separation", 12)
	add_row("Language", language_picker())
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
	add_row("Sound effects", sounds)
	if Online.available():
		var share := CheckButton.new()
		share.button_pressed = SaveData.share_online
		share.toggled.connect(func(on: bool):
			SaveData.share_online = on
			SaveData.save()
			Online.send_unsent())
		add_row("Share runs online", share)


# F11 changes full screen while the settings are open, too.
func show_fullscreen() -> void:
	fullscreen.set_pressed_no_signal(SaveData.fullscreen)


# Each language by its own name; picking one switches to it at once.
func language_picker() -> OptionButton:
	var picker := OptionButton.new()
	picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var codes := App.LANGUAGES.keys()
	for code in codes:
		picker.add_item(App.LANGUAGES[code])
	picker.select(codes.find(SaveData.language))
	picker.item_selected.connect(func(index): App.set_language(codes[index]))
	return picker


# The label's text is the English, which the label translates, also after a language change.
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
