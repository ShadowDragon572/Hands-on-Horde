## Sits far away and shells the player. Every shot drops a MortarStrike where they stand.
## It never moves, and it's loud and flashes on every shot so players can hunt it down.
extends Enemy

@export_group("Mortar")
## Put mortar_strike.tscn here, never this mortar's own scene.
@export var strike_scene : PackedScene
@export var fire_range : float = 70.0
## Won't fire at a player this close. Reaching it is the reward for hunting it.
@export var min_fire_range : float = 6.0
@export var fire_cooldown : float = 8.0
## Strikes land up to this far from the player, so every shot isn't perfectly centered.
@export var aim_spread : float = 1.5

@export_group("Shell")
## How far above the higher end (barrel or landing spot) the shell's arc peaks, in meters.
## High enough to clear walls, so the player sees it come over from the mortar's side.
@export var shell_arc_height : float = 18.0
@export var shell_color : Color = Color(1.0, 0.55, 0.1)

@export_group("Launch Sound")
@export var launch_sound : AudioStream
@export var launch_volume_db : float = 6.0
## How far the sound carries. The default for 3D sounds is 10, so 40 is heard across the map.
@export var launch_unit_size : float = 40.0
## How hard the sound pans left/right. 1 is normal; higher makes the direction easier to hear.
@export var launch_panning : float = 2.0

var cooldown_left : float = 0.0
var launch_sfx : AudioStreamPlayer3D

@onready var flash: OmniLight3D = $Flash


func _ready() -> void:
	super()
	add_to_group("stationary")  # Tells the wave manager this spot is taken for good.

	launch_sfx = AudioStreamPlayer3D.new()
	launch_sfx.stream = launch_sound
	launch_sfx.bus = &"SFX"
	launch_sfx.volume_db = launch_volume_db
	launch_sfx.unit_size = launch_unit_size
	launch_sfx.panning_strength = launch_panning
	add_child(launch_sfx)
	cooldown_left = fire_cooldown * 0.5  # First shot comes early, so players notice it quickly.


func _physics_process(delta: float) -> void:
	cooldown_left -= delta
	super(delta)


## Replaces Enemy's chase. Never moves; just waits for a shot.
func _update_chase(delta: float) -> Vector3:
	_face(_flat_direction_to(target.global_position), delta)
	var dist := global_position.distance_to(target.global_position)
	if cooldown_left <= 0.0 and dist <= fire_range and dist >= min_fire_range and not status.is_blinded():
		_start_windup()  # Enemy's lean and color flash become the "loading" tell.
	return Vector3.ZERO


## Called when the windup ends. Fires instead of lunging.
func _release_attack() -> void:
	state = State.CHASE
	cooldown_left = fire_cooldown
	_tween_lean(0.0, 0.2)
	if launch_sound:
		launch_sfx.play()
	_flash()

	if strike_scene:
		# A random spot within aim_spread of the player, snapped down onto the floor.
		var offset := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf() * aim_spread
		var strike := strike_scene.instantiate() as MortarStrike
		get_tree().current_scene.add_child(strike)
		var landing := _ground_below(target.global_position + offset + Vector3.UP)
		strike.global_position = landing
		# The shell lands exactly when the strike goes off.
		_fire_shell(landing, strike.delay)


## A quick burst of light on each shot, so players can spot where it's firing from.
func _flash() -> void:
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 8.0, 0.05)
	tween.tween_property(flash, "light_energy", 0.0, 0.4)


## A glowing shell that arcs from the barrel to the landing spot. Players look up when the
## warning circle appears, see the shell coming in, and can follow it back to the mortar.
func _fire_shell(to: Vector3, flight_time: float) -> void:
	var shell := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.35
	mesh.height = 0.7
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # Glows, ignores lighting.
	mat.albedo_color = shell_color
	mesh.material = mat
	shell.mesh = mesh
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# A small light that travels with it, so it also lights up walls it passes.
	var glow := OmniLight3D.new()
	glow.light_color = shell_color
	glow.light_energy = 4.0
	glow.omni_range = 8.0
	shell.add_child(glow)

	# Added to the level, not the mortar, so the shell keeps flying if the mortar dies.
	get_tree().current_scene.add_child(shell)
	var from := flash.global_position
	var top := maxf(from.y, to.y) + shell_arc_height
	shell.global_position = from

	# tween_method calls the function every frame with t going from 0 to 1.
	var tween := shell.create_tween()
	tween.tween_method(func(t: float): shell.global_position = arc_point(from, to, top, t),
			0.0, 1.0, flight_time)
	tween.tween_callback(shell.queue_free)
