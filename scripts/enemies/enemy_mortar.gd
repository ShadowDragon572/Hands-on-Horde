## Sits far away and shells the player. Every shot drops a MortarStrike where they stand.
## It never moves, and it's loud and flashes on every shot so players can hunt it down.
extends Enemy

@export_group("Mortar")
## Put mortar_strike.tscn here, never this mortar's own scene.
@export var strike_scene : PackedScene
@export var fire_range : float = 70.0
## Won't fire at a player this close. Reaching it is the reward for hunting it.
@export var min_fire_range : float = 6.0
@export var fire_cooldown : float = 4.0
## Strikes land up to this far from the player, so every shot isn't perfectly centered.
@export var aim_spread : float = 1.5

@export_group("Launch Sound")
@export var launch_sound : AudioStream
@export var launch_volume_db : float = 6.0
## How far the sound carries. The default for 3D sounds is 10, so 40 is heard across the map.
@export var launch_unit_size : float = 40.0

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
	add_child(launch_sfx)
	cooldown_left = fire_cooldown * 0.5  # First shot comes early, so players notice it quickly.


func _physics_process(delta: float) -> void:
	cooldown_left -= delta
	super(delta)


## Replaces Enemy's chase. Never moves; just waits for a shot.
func _update_chase(delta: float) -> Vector3:
	_face(_flat_direction_to(target.global_position), delta)
	var dist := global_position.distance_to(target.global_position)
	if cooldown_left <= 0.0 and dist <= fire_range and dist >= min_fire_range:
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
		var strike := strike_scene.instantiate()
		get_tree().current_scene.add_child(strike)
		strike.global_position = _ground_below(target.global_position + offset + Vector3.UP)


## A quick burst of light on each shot, so players can spot where it's firing from.
func _flash() -> void:
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 8.0, 0.05)
	tween.tween_property(flash, "light_energy", 0.0, 0.4)
