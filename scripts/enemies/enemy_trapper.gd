## A weaker lunger that throws a short fence of mines across where you're heading.
## Walking around one mine is easy; walking around a line of them means turning back,
## jumping a gap you shot open, or eating the blast.
extends Enemy

@export_group("Mines")
## Put mine.tscn here, never this enemy's own scene.
@export var mine_scene : PackedScene
## Seconds between throws.
@export var throw_interval : float = 5.0
## Only throws when the player is this close, so mines land where the fight is.
@export var throw_range : float = 20.0
## Mines per throw. They land in a line across the player's path.
@export var mines_per_throw : int = 3
## Gap between mines in the line. Keep it under twice the mine's trigger_radius so nobody slips between.
@export var mine_spacing : float = 2.5
## How far ahead of the player to aim, in seconds of their current movement.
@export var lead_time : float = 0.8
## The line never lands closer to the player than this, so mines don't appear under their feet.
@export var min_throw_distance : float = 4.0
## Seconds the mines spend in the air. They arm a moment after landing (mine.arm_time).
@export var flight_time : float = 0.6
@export var throw_arc_height : float = 3.0
## Mines from this enemy that can be out at once. Old ones expire or get set off.
@export var max_mines : int = 6

var throw_timer : float = 0.0
## Mines we've thrown. Untyped, because filter() hands back a plain Array.
var mines : Array = []


func _ready() -> void:
	super()
	throw_timer = throw_interval * 0.5  # First throw comes early, so players learn what it does.

func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or target.get("is_dead"):
		return
	throw_timer -= delta
	# Only while chasing and on the ground: not mid-lunge, mid-jump or winding up.
	if throw_timer <= 0.0 and state == State.CHASE and is_on_floor() and not status.is_stunned() and not status.is_blinded():
		_try_throw()


func _try_throw() -> void:
	# Forget mines that already exploded or expired.
	mines = mines.filter(func(m): return is_instance_valid(m))
	if mines.size() + mines_per_throw > max_mines:
		return  # The timer stays at 0, so it throws as soon as there's room.
	var to_player := target.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > throw_range:
		return
	throw_timer = throw_interval

	# Where the player will be soon if they keep moving the same way.
	var player_velocity : Vector3 = target.get("velocity")
	player_velocity.y = 0.0
	var aim := target.global_position + player_velocity * lead_time

	# Which way they're heading. Standing still: use the line from us to them,
	# so the fence lands behind them and blocks backing away.
	var heading := player_velocity.normalized() if player_velocity.length() > 1.0 else to_player.normalized()

	# Keep the fence out of the player's personal space.
	var lead := aim - target.global_position
	lead.y = 0.0
	if lead.length() < min_throw_distance:
		aim = target.global_position + heading * min_throw_distance

	# The fence runs sideways across the heading, centred on the aim point.
	var across := heading.cross(Vector3.UP).normalized()
	for i in mines_per_throw:
		var offset := (i - (mines_per_throw - 1) / 2.0) * mine_spacing
		_throw_mine(aim + across * offset)


## Lobs one mine from our hands to `spot`, snapped onto the floor.
func _throw_mine(spot: Vector3) -> void:
	var landing := _ground_below(spot + Vector3.UP * 2.0) + Vector3.UP * 0.08
	var from := global_position + Vector3.UP * 1.2
	var mine := mine_scene.instantiate()
	get_tree().current_scene.add_child(mine)
	mine.global_position = from
	mines.append(mine)

	var top := maxf(from.y, landing.y) + throw_arc_height
	var tween := mine.create_tween()
	tween.tween_method(func(t: float): mine.global_position = arc_point(from, landing, top, t),
			0.0, 1.0, flight_time)
