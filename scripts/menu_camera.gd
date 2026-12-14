## Slow, drifting camera for the title screen.
## Two modes:
##   - Give it a PathFollow3D: it glides along that Path3D forever (loop it).
##   - No PathFollow3D: it orbits around look_target. Good for a 2-minute first test.
## If look_target is set, it always faces that point; otherwise it faces along the path.
extends Camera3D

@export var path_follow : PathFollow3D
@export var look_target : Node3D

@export_group("Path mode")
## Metres per second along the path. Slow reads as "cinematic": try 1.5 to 3.
@export var path_speed := 2.0

@export_group("Orbit mode")
@export var orbit_degrees_per_second := 4.0
@export var orbit_radius := 25.0
@export var orbit_height := 12.0

var _angle := 0.0


func _ready() -> void:
	# The game is paused behind the title screen, so the camera has to keep moving anyway.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if path_follow:
		path_follow.progress += path_speed * delta
		if look_target:
			global_position = path_follow.global_position
		else:
			# PathFollow3D faces down the path (-Z forward), same as a camera.
			global_transform = path_follow.global_transform
	elif look_target:
		_angle += deg_to_rad(orbit_degrees_per_second) * delta
		var offset := Vector3(cos(_angle), 0.0, sin(_angle)) * orbit_radius
		global_position = look_target.global_position + offset + Vector3.UP * orbit_height

	if look_target and not global_position.is_equal_approx(look_target.global_position):
		look_at(look_target.global_position)
