## A one-line tip that fades in near the bottom of the screen, then fades out.
## Anything in the game can show one without knowing where this label lives:
##     get_tree().call_group("hint", "show_hint", "Some text")
extends Label

## Seconds the tip stays fully visible.
@export var hold_time: float = 5.0

var tween: Tween


func _ready() -> void:
	add_to_group("hint")
	# self_modulate, not modulate: hud.gd already uses modulate to hide the HUD behind menus.
	self_modulate.a = 0.0


func show_hint(message: String) -> void:
	text = message
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(self, "self_modulate:a", 1.0, 0.25)
	tween.tween_interval(hold_time)
	tween.tween_property(self, "self_modulate:a", 0.0, 0.6)
