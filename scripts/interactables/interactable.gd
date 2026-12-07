@tool
extends StaticBody3D
class_name Interactable

var can_interact: bool = true

func get_prompt() -> String:
	return ""
	
func interact(_player : Player) -> void:
	pass

func interact_alt(_player : Player) -> void:
	pass
