## Master / Music / SFX volume / and mouse sensitivity sliders.
## Lives inside the start menu, and you can drop the same scene into the pause menu.
## Volumes are saved to user://settings.cfg so they stick between launches.
class_name AudioSettings
extends Control

## The start menu (or pause menu) listens to this to switch back to its buttons.
signal back_pressed

const SAVE_PATH := "user://settings.cfg"
## Bus names must match the buses in the Audio panel at the bottom of the editor.
const BUSES : Array[String] = ["Master", "Music", "SFX"]
const SENSITIVITY_MIN := 0.25
const SENSITIVITY_MAX := 3.0

## Multiplies the player's look_speed. Static, so the player reads it straight from the class:
## AudioSettings.sensitivity. 1.0 = the game's default feel.
static var sensitivity : float = 1.0

# Slider and "80%" label for each bus. Found by % unique name, so you can rearrange freely.
@onready var _sliders := {
	"Master": %MasterSlider,
	"Music": %MusicSlider,
	"SFX": %SFXSlider,
}
@onready var _value_labels := {
	"Master": %MasterValue,
	"Music": %MusicValue,
	"SFX": %SFXValue,
}

func _ready() -> void:
	# Menus run while the game is paused, so this has to keep processing.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name in BUSES:
		var slider : HSlider = _sliders[bus_name]
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value_changed.connect(_on_slider_changed.bind(bus_name))
		# Play a test sound when you let go of the slider, so you hear the new level.
		slider.drag_ended.connect(func(_changed): _play_test_sound(bus_name))
	var sens : HSlider = %SensitivitySlider
	sens.min_value = SENSITIVITY_MIN
	sens.max_value = SENSITIVITY_MAX
	sens.step = 0.05
	sens.value_changed.connect(_on_sensitivity_changed)
	%BackButton.pressed.connect(_on_back)
	visibility_changed.connect(_refresh)  # Re-read the volumes every time the page opens.
	_refresh()

## Shows the current bus volumes, without triggering a save.
func _refresh() -> void:
	for bus_name in BUSES:
		var slider : HSlider = _sliders[bus_name]
		slider.set_value_no_signal(get_volume(bus_name))
		_update_label(bus_name, slider.value)
	%SensitivitySlider.set_value_no_signal(sensitivity)
	%SensitivityValue.text = "%.2fx" % sensitivity
	
func _unhandled_input(event: InputEvent) -> void:
	# Esc backs out of settings like the Back button.
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		_on_back()
		get_viewport().set_input_as_handled()


func _on_slider_changed(value: float, bus_name: String) -> void:
	set_volume(bus_name, value)
	_update_label(bus_name, value)
	save_settings()

func _on_sensitivity_changed(value: float) -> void:
	sensitivity = value
	%SensitivityValue.text = "%.2fx" % value
	save_settings()

func _on_back() -> void:
	save_settings()
	back_pressed.emit()


func _update_label(bus_name: String, value: float) -> void:
	_value_labels[bus_name].text = "%d%%" % roundi(value * 100.0)


func _play_test_sound(bus_name: String) -> void:
	var test : AudioStreamPlayer = get_node_or_null("%TestSound")
	if test == null or test.stream == null or bus_name == "Music":
		return
	test.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	test.play()


# --- Static helpers: callable from anywhere as AudioSettings.load_settings() etc. ---

## Linear volume 0..1 for a bus (1 = 0 dB, the editor default).
static func get_volume(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return 1.0
	return AudioServer.get_bus_volume_linear(idx)


static func set_volume(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		push_warning("AudioSettings: no audio bus named '%s'. Add it in the Audio panel." % bus_name)
		return
	AudioServer.set_bus_volume_linear(idx, value)
	# Linear 0 is -inf dB, but muting as well makes "0%" truly silent.
	AudioServer.set_bus_mute(idx, value <= 0.001)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)  # Keep any other sections that might be added later.
	for bus_name in BUSES:
		cfg.set_value("audio", bus_name, get_volume(bus_name))
	cfg.set_value("controls", "sensitivity", sensitivity)
	cfg.save(SAVE_PATH)


## Call once on boot (the start menu does) so saved volumes apply before anything plays.
static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return  # First launch: nothing saved yet.
	for bus_name in BUSES:
		set_volume(bus_name, cfg.get_value("audio", bus_name, 1.0))
	sensitivity = clampf(cfg.get_value("controls", "sensitivity", 1.0), SENSITIVITY_MIN, SENSITIVITY_MAX)
