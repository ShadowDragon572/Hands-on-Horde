extends Control

signal opened
signal closed

var _player : Player
var wave_manager

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_player = get_tree().get_first_node_in_group("player")
	wave_manager = get_tree().get_first_node_in_group("wave_manager")
	wave_manager.run_won.connect(_on_run_won)
	
	%KeepGoingButton.pressed.connect(_keep_going)
	%VictoryMenuButton.pressed.connect(_go_to_main_menu)
	
func _on_run_won():
	await get_tree().create_timer(2.0, false).timeout
	if _player.is_dead: return
	
	%VictorySummary.text = wave_manager.get_run_summary()
	show()
	get_tree().paused = true
	_player.release_mouse()
	opened.emit()

func _keep_going() -> void:
	hide()
	get_tree().paused = false
	if _player:
		_player.capture_mouse()
	closed.emit()

func _go_to_main_menu() -> void:
	preload("res://scripts/gui/start_menu.gd")._has_started = false  # Show the title again.
	Areas.reset()
	get_tree().reload_current_scene()
