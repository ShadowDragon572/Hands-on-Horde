extends Marker3D
class_name SpawnPoint

@export var area_id : StringName = &"spawn"

func _enter_tree() -> void:
	add_to_group("enemy_spawn")
