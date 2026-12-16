## Hovers above the crowd and shoots slow orbs at the player when it can see them.
## Health, souls, the windup tell and sounds all come from Enemy.
extends Enemy

@export_group("Hover")
## Height of the body's center above the floor. Above the crowd, but still in melee reach.
@export var hover_height : float = 2.5
## How quickly it settles to that height. Higher is stiffer.
@export var hover_stiffness : float = 5.0
## Gentle up-and-down bob in meters. 0 turns it off.
@export var bob_amount : float = 0.15
@export var bob_speed : float = 2.0

@export_group("Shooting")
## The orb it fires. Put enemy_projectile.tscn here, never this floater's own scene.
@export var projectile_scene : PackedScene
## Starts aiming when the player is this close (flat distance) and in sight.
@export var attack_range : float = 16.0
## Backs away when the player is closer than this.
## Seconds between shots. It keeps moving during this, unlike Enemy's RECOVER pause.
@export var shot_cooldown : float = 1.5
@export var keep_away_distance : float = 7.0
## Backing-off speed as a share of `speed`. Keep it under 1 so even melee can catch it.
@export_range(0.0, 1.0) var retreat_multiplier : float = 0.7
## Where on the player to aim. Their origin is at their feet.
@export var aim_height : float = 1.0
## How wide the line-of-sight check is. Slightly wider than the orb, so it won't fire past a corner it can't clear.
@export var shot_clearance : float = 0.35

## The floor straight below us, found once per frame in _apply_gravity().
var floor_point : Vector3
var bob_time : float = 0.0
var cooldown_left : float = 0.0

func _ready() -> void:
	super()
	# Ground enemies pass under floaters instead of piling up against them.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		_ignore_enemy(enemy)
	get_tree().node_added.connect(func(node): if node is Enemy: _ignore_enemy.call_deferred(node))

func _ignore_enemy(enemy: Node) -> void:
	if enemy == self or not is_instance_valid(enemy): return
	if enemy.get_script() == get_script(): return  # Floaters still bump into each other.
	add_collision_exception_with(enemy)
	enemy.add_collision_exception_with(self)

func _physics_process(delta: float) -> void:
	cooldown_left -= delta
	super(delta)

## Replaces Enemy's gravity. Instead of falling, ease toward a set height above the floor.
func _apply_gravity(delta: float) -> void:
	bob_time += delta
	var query := PhysicsRayQueryParameters3D.create(
		global_position, global_position + Vector3.DOWN * 20.0, ground_mask)
	query.exclude = _ignored_bodies()  # Ignoring enemies means it won't hop over heads.
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	floor_point = hit.position if hit else global_position + Vector3.DOWN * hover_height

	var wanted_y := floor_point.y + hover_height + sin(bob_time * bob_speed) * bob_amount
	velocity.y = (wanted_y - global_position.y) * hover_stiffness


## Enemy's stuck check counts "off the floor and not falling" as wedged.
## That's exactly what hovering looks like, so the floater skips it.
func _check_stuck(_move_dir: Vector3, _delta: float) -> void:
	pass

## Keeps aiming (and fires on time) like Enemy, but also backs off if you rush it.
func _update_windup(delta: float) -> Vector3:
	var move := Vector3.ZERO
	if _flat_distance_to_player() < keep_away_distance:
		speed_multiplier = retreat_multiplier
		move = _retreat_direction()
	super(delta)  # Faces you, locks aim, and calls _release_attack() when the timer ends.
	return move

## Replaces Enemy's chase. Move toward the player until they're in range and in sight,
## back off if they get too close, otherwise wind up a shot.
func _update_chase(delta: float) -> Vector3:
	_face(_flat_direction_to(target.global_position), delta)  # Always watching you.
	speed_multiplier = 1.0

	var dist := _flat_distance_to_player()
	if dist > attack_range or not _can_see_player(): # Floater isn't in attack range
		return _path_direction()

	if dist < keep_away_distance: # Floater is within the keep away distance
		speed_multiplier = retreat_multiplier
		return _retreat_direction()
	
	if cooldown_left > 0.0: # Checks reload only after retreat
		return Vector3.ZERO  # In range but reloading: hover in place.
	
	if status.is_blinded(): return Vector3.ZERO
	
	_start_windup()
	return Vector3.ZERO


## Called when the windup ends. Fires an orb instead of lunging.
func _release_attack() -> void:
	_play_sound(lunge_sound)  # The Lunge Sound slot doubles as the shot sound.
	if projectile_scene:
		var shot := projectile_scene.instantiate() as EnemyProjectile
		get_tree().current_scene.add_child(shot)
		var aim := target.global_position + Vector3.UP * aim_height
		shot.launch(global_position, aim - global_position)
	state = State.CHASE  # Straight back to moving. No RECOVER pause.
	cooldown_left = shot_cooldown
	_tween_lean(0.0, 0.2)  # Undo the windup lean, which _start_recover() used to do.


func _flat_distance_to_player() -> float:
	var to_player := target.global_position - global_position
	to_player.y = 0.0
	return to_player.length()

## Bodies that never block the floater's checks: itself, the player, and every enemy.
func _ignored_bodies() -> Array[RID]:
	var ignore : Array[RID] = [get_rid(), (target as CollisionObject3D).get_rid()]
	for enemy in get_tree().get_nodes_in_group("enemies"):
		ignore.append((enemy as CollisionObject3D).get_rid())
	return ignore

## True if an orb fired now would reach the player. Sweeps a sphere the size of the shot,
## so corners the orb would clip count as blocked. Other enemies don't block it.
func _can_see_player() -> bool:
	var aim := target.global_position + Vector3.UP * aim_height
	var sphere := SphereShape3D.new()
	sphere.radius = shot_clearance

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis(), global_position)
	query.motion = aim - global_position
	query.collision_mask = ground_mask
	query.exclude = _ignored_bodies()

	# cast_motion() returns how far along `motion` the sphere gets before touching something.
	# 1.0 means it made it all the way, so the shot is clear.
	var clear := get_world_3d().direct_space_state.cast_motion(query)
	return clear[0] >= 1.0


## Follows the navmesh path toward the player. Asks the navigation server directly,
## because the NavigationAgent expects its body to stand on the path, not hover above it.
func _path_direction() -> Vector3:
	var map := navigation_agent_3d.get_navigation_map()
	var from := NavigationServer3D.map_get_closest_point(map, floor_point)
	var to := NavigationServer3D.map_get_closest_point(map, target.global_position)
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	# Head for the first corner that's actually ahead, not the one we're floating over.
	for point in path:
		if Vector2(point.x - from.x, point.z - from.z).length() > 0.5:
			return _flat_direction_to(point)
	return _flat_direction_to(target.global_position)


## A step away from the player, kept on the navmesh so it slides along walls instead of leaving the map.
func _retreat_direction() -> Vector3:
	var away := -_flat_direction_to(target.global_position)
	var map := navigation_agent_3d.get_navigation_map()
	var spot := NavigationServer3D.map_get_closest_point(map, global_position + away * 2.0)
	var to_spot := spot - global_position
	to_spot.y = 0.0
	if to_spot.length() < 0.3:
		return Vector3.ZERO  # Cornered. It stays put, so the player gets to catch it.
	return to_spot.normalized()
