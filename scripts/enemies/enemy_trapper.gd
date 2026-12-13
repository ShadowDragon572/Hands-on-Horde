## A weaker lunger that drops mines while it chases. In a loop the horde follows your path,
## so its mines end up on your next lap. Players who don't loop rarely cross them.
extends Enemy

@export_group("Mines")
## Put mine.tscn here, never this enemy's own scene.
@export var mine_scene : PackedScene
@export var drop_interval : float = 4.0
## Mines from this enemy that can be out at once. Old ones expire or get set off.
@export var max_mines : int = 3
## Won't drop a mine this close to the player, so one never appears right at their feet.
@export var min_drop_distance : float = 6.0

var drop_timer : float = 0.0
## Mines we've dropped. Untyped, because filter() hands back a plain Array.
var mines : Array = []


func _ready() -> void:
	super()
	drop_timer = drop_interval


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or target.get("is_dead"):
		return
	drop_timer -= delta
	# Only while chasing and on the ground: not mid-lunge, mid-jump or winding up.
	if drop_timer <= 0.0 and state == State.CHASE and is_on_floor():
		_try_drop_mine()


func _try_drop_mine() -> void:
	# Forget mines that already exploded or expired.
	mines = mines.filter(func(m): return is_instance_valid(m))
	if mines.size() >= max_mines:
		return  # The timer stays at 0, so it drops again as soon as one is gone.
	if global_position.distance_to(target.global_position) < min_drop_distance:
		return

	drop_timer = drop_interval
	var mine := mine_scene.instantiate()
	get_tree().current_scene.add_child(mine)
	mine.global_position = _ground_below(global_position) + Vector3.UP * 0.08
	mines.append(mine)
