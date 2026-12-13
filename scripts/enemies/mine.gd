## Left behind by the trap setter. Arms after a moment, then goes off when the player
## comes close, even mid-jump. Shoot or hit it to set it off early: that only hurts enemies.
class_name Mine
extends StaticBody3D

enum MineState { ARMING, ARMED, FUSE }

@export var arm_time : float = 1.0
@export var trigger_radius : float = 1.5
## How high above the mine still counts. Your jump peaks around 1 m, so you can't hop over it.
@export var trigger_height : float = 2.5
## Short beep between triggering and blowing up. A sprinting player can just about escape.
@export var fuse_time : float = 0.35
@export var blast_radius : float = 3.0
@export var player_damage : int = 20
@export var enemy_damage : int = 30
## Fizzles out after this many seconds, so a loop is only blocked for a while.
@export var lifetime : float = 20.0
@export var explosion_effect : PackedScene
@export var fuse_sound : AudioStream

var state : MineState = MineState.ARMING
var age : float = 0.0
var fuse_left : float = 0.0
var exploded : bool = false
var player : Node3D

@onready var light: MeshInstance3D = $Light


func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")


func _physics_process(delta: float) -> void:
	age += delta
	match state:
		MineState.ARMING:
			light.visible = false
			if age >= arm_time:
				state = MineState.ARMED
		MineState.ARMED:
			light.visible = fmod(age, 0.8) < 0.4  # Slow blink: "I'm live."
			if age >= lifetime:
				queue_free()
			elif _player_close():
				_light_fuse()
		MineState.FUSE:
			light.visible = fmod(age, 0.1) < 0.05  # Fast blink: "run."
			fuse_left -= delta
			if fuse_left <= 0.0:
				_detonate(false)


## Flat distance for the circle, plus a height window so jumping over still counts.
func _player_close() -> bool:
	var to_player := player.global_position - global_position
	var height := to_player.y
	to_player.y = 0.0
	return to_player.length() <= trigger_radius and height > -0.5 and height < trigger_height


func _light_fuse() -> void:
	state = MineState.FUSE
	fuse_left = fuse_time
	if fuse_sound:
		var sfx := AudioStreamPlayer3D.new()
		sfx.stream = fuse_sound
		sfx.bus = &"SFX"
		add_child(sfx)
		sfx.play()


## Your hitscan and melee call this, because the mine has take_damage(). Any hit sets it off.
func take_damage(_amount: int = 1, _rewarded: bool = true) -> void:
	_detonate(true)


func _detonate(shot_by_player: bool) -> void:
	if exploded:
		return
	exploded = true
	# Shooting it never hurts you, same rule as the drone. Enemies only drop souls if you shot it,
	# so walking a crowd into mines can't be farmed.
	var hurt_player := 0 if shot_by_player else player_damage
	Blast.detonate(get_tree(), global_position, blast_radius,
			hurt_player, enemy_damage, explosion_effect, shot_by_player, self)
	queue_free()
