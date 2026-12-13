## The small wave panel at the top centre: "Wave 2  ·  4 enemies left".
## The countdown between waves lives in the break prompt (wave_banner.gd), not here.
extends Control

## Color of the count once the last enemies are marked.
@export var marked_color: Color = Color(1.0, 0.35, 0.3)

@onready var wave_label: Label = %WaveLabel
@onready var enemies_label: Label = %EnemiesLabel

var wave_manager  # Untyped on purpose, so reading its reveal_at export is allowed.

func _ready() -> void:
	# Before wave 1 there's no wave yet, so say which one is coming.
	wave_label.text = "Wave 1 incoming"
	enemies_label.hide()

	wave_manager = get_tree().get_first_node_in_group("wave_manager")
	if wave_manager == null:
		push_error("WaveHUD: no WaveManager found in group 'wave_manager'")
		return

	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.wave_cleared.connect(_on_wave_cleared)
	wave_manager.enemies_left_changed.connect(_on_enemies_left_changed)
	wave_manager.last_enemies_revealed.connect(_on_enemies_revealed)
		
func _on_wave_started(wave_number: int) -> void:
	wave_label.text = "Wave %d" % wave_number
	enemies_label.show()

func _on_wave_cleared(wave_number: int) -> void:
	wave_label.text = "Wave %d cleared" % wave_number
	enemies_label.hide()

func _on_enemies_revealed() -> void:
	_on_enemies_left_changed(wave_manager.enemies_left)

func _on_enemies_left_changed(count: int) -> void:
	var text := "·   %d %s left" % [count, "enemy" if count == 1 else "enemies"]
	# Once the last few are marked, say so and turn red, so the player knows to look for the "!".
	if count > 0 and wave_manager.enemies_revealed:
		text += "  (marked)"
		enemies_label.add_theme_color_override("font_color", marked_color)
	else:
		enemies_label.remove_theme_color_override("font_color")
	enemies_label.text = text
