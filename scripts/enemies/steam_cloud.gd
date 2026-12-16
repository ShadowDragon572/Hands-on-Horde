## The cloud Steam (Fire + Water) leaves behind. For a few seconds, enemies inside it
## are slowed and can't start an attack. Built in code: Reactions spawns it.
class_name SteamCloud
extends Node3D

var radius : float = 4.0
var lifetime : float = 3.0
var color : Color = Color(1, 1, 1, 0.3)

var _tick : float = 0.0
var _mesh : MeshInstance3D


func _ready() -> void:
	var sphere := SphereMesh.new()  # Radius 1, so scale = size in metres.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # Still visible from inside the cloud.
	mat.albedo_color = color
	sphere.material = mat

	_mesh = MeshInstance3D.new()
	_mesh.mesh = sphere
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.scale = Vector3(radius, radius * 0.5, radius)  # Squashed: a low, wide cloud.
	_mesh.position.y = radius * 0.25
	_mesh.transparency = 1.0
	add_child(_mesh)

	# Fade in, hang around, fade out, then delete itself.
	var tween := create_tween()
	tween.tween_property(_mesh, "transparency", 0.0, 0.25)
	tween.tween_interval(maxf(lifetime - 0.85, 0.0))
	tween.tween_property(_mesh, "transparency", 1.0, 0.6)
	tween.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2  # Checking 5 times a second is plenty.
	for enemy in Reactions.enemies_near(get_tree(), global_position, radius):
		enemy.status.steam_for(0.4)  # A bit longer than the tick, so it never flickers off.
