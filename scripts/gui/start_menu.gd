## Title screen shown on top of the real level when the game boots.
## It pauses the game, switches to the drifting menu camera and hides the HUD.
## Play fades to black, gives control back to the player's camera, and frees itself.
##
## Put the StartMenu scene as the LAST child of Main in main.tscn, so the player
## and HUD are ready before this runs.
extends CanvasLayer

## Static vars survive reload_current_scene(), so Restart after death skips the menu.
static var _has_started := false

## The Camera3D with menu_camera.gd, inside the SubViewport with the level.
@export var menu_camera : Camera3D
## The HUD CanvasLayer in main.tscn.
@export var hud : CanvasLayer
@export var fade_time := 0.8
@export var music_fade_in := 2.5

var _music_tween : Tween

var _player
var _game_camera : Camera3D

@onready var menu_root : Control = %MenuRoot
@onready var main_page : Control = %MainPage
@onready var settings_page : AudioSettings = %AudioSettings
@onready var fade : ColorRect = %Fade
@onready var menu_music : AudioStreamPlayer = get_node_or_null("MenuMusic")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Apply saved volumes first, even when we skip the menu after a restart.
	AudioSettings.load_settings()
	if _has_started:
		if menu_camera:
			menu_camera.queue_free()
		queue_free()
		return

	%PlayButton.pressed.connect(_on_play)
	%SettingsButton.pressed.connect(_show_settings.bind(true))
	%QuitButton.pressed.connect(func(): get_tree().quit())
	settings_page.back_pressed.connect(_show_settings.bind(false))
	_show_settings(false)
	fade.color.a = 0.0
	# Deferred so it runs after every _ready, including the player capturing the mouse.
	_open.call_deferred()
	
	var logo : TextureRect = $MenuRoot/Margin/VBox/TitleImage
	logo.pivot_offset = logo.custom_minimum_size / 2.0
	var pulse := create_tween().set_loops()
	pulse.tween_property(logo, "scale", Vector2(1.03, 1.03), 1.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(logo, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_SINE)
	

func _open() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if menu_camera:
		# The 3D cameras live in the SubViewport, so ask the camera's own viewport.
		_game_camera = menu_camera.get_viewport().get_camera_3d()
		menu_camera.make_current()
	if hud:
		hud.visible = false
	get_tree().paused = true
	if _player:
		_player.release_mouse()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	%PlayButton.grab_focus()
	_fade_in_music()
	
func _fade_in_music() -> void:
	if menu_music == null:
		return
	var target_db := menu_music.volume_db
	menu_music.volume_db = -60.0
	menu_music.play()
	_music_tween = create_tween()
	_music_tween.tween_property(menu_music, "volume_db", target_db, music_fade_in) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _show_settings(on: bool) -> void:
	main_page.visible = not on
	settings_page.visible = on


func _on_play() -> void:
	_has_started = true
	menu_root.mouse_filter = Control.MOUSE_FILTER_STOP  # Block double clicks during the fade.
	for b in [%PlayButton, %SettingsButton, %QuitButton]:
		b.disabled = true
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, fade_time * 0.5)
	tween.tween_callback(_start_game)
	tween.tween_property(fade, "color:a", 0.0, fade_time * 0.5)
	tween.tween_callback(queue_free)
	if _music_tween: _music_tween.kill()
	if menu_music:
		create_tween().tween_property(menu_music, "volume_db", -60.0, fade_time)

## Runs while the screen is black, so the camera swap is hidden.
func _start_game() -> void:
	menu_root.hide()
	if _game_camera and is_instance_valid(_game_camera):
		_game_camera.make_current()
	if menu_camera:
		menu_camera.queue_free()
	if hud:
		hud.visible = true
	get_tree().paused = false
	if _player:
		_player.capture_mouse()
