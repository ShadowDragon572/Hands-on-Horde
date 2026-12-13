## A warning circle on the ground. The inner disc fills up, then the strike lands.
## The mortar spawns this where the player is standing.
class_name MortarStrike
extends Node3D

## Size of the danger zone in meters. The meshes are 1 m, so this scales them.
@export var radius : float = 7.0
## Seconds from the warning appearing to the blast.
@export var delay : float = 1.2
@export var player_damage : int = 30
@export var explosion_effect : PackedScene
## Plays when the warning appears (an incoming whistle). Optional.
@export var incoming_sound : AudioStream

@onready var ring: MeshInstance3D = $Ring
@onready var fill: MeshInstance3D = $Fill


func _ready() -> void:
	ring.scale = Vector3(radius, 1.0, radius)
	fill.scale = Vector3(0.01, 1.0, 0.01)

	# Grow the inner disc to the full ring, then land. The disc is the countdown.
	var tween := create_tween()
	tween.tween_property(fill, "scale", Vector3(radius, 1.0, radius), delay)
	tween.tween_callback(_land)

	if incoming_sound:
		var sfx := AudioStreamPlayer3D.new()
		sfx.stream = incoming_sound
		sfx.bus = &"SFX"
		add_child(sfx)
		sfx.play()


func _land() -> void:
	# Enemy damage is 0, so players can't bait strikes onto the horde.
	Blast.detonate(get_tree(), global_position, radius, player_damage, 0, explosion_effect)
	queue_free()
