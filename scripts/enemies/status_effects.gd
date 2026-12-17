## Lives on every enemy; Enemy makes it in _ready(). Remembers which element statuses
## the enemy has and how long each one lasts, and does what each one does:
## Burning hurts over time, Soaked slows, Shocked stuns, Windswept pushes and lightens.
## Part 2 adds reactions in apply().
class_name StatusEffects
extends Node

## How strongly the enemy is tinted with its newest status's colour.
const TINT_ALPHA := 0.35

var enemy : Enemy

## ElementData.Kind -> the ElementData that put it there. Its numbers drive the effect.
## Kept in order, newest last, so the tint shows the latest status.
var _elements : Dictionary = {}
## ElementData.Kind -> seconds left.
var _time_left : Dictionary = {}
## ElementFX.Look -> its emitter on this enemy. Built the first time it's needed.
var _fx : Dictionary = {}

var _burn_wait : float = 0.0    # Seconds until the next burn tick.
var _splash_wait : float = 0.0  # Can't splash again until this runs out.
var _stun_left : float = 0.0    # Seconds of stun left.
var _stun_immune : float = 0.0  # Can't be stunned again until this runs out.
var _knock_wait : float = 0.0   # Can't be pushed again until this runs out.
var _react_wait : float = 0.0  # Can't react again until this runs out.
var _chill_left : float = 0.0   # Seconds of Chill left (a heavy slow).
var _steam_left : float = 0.0   # Seconds left inside Steam (slowed, can't attack).
var _arc_wait : float = 0.0  # Seconds until the next little arc.
var _tint : StandardMaterial3D


func _ready() -> void:
	# The hit flash is already an overlay on every mesh of the enemy.
	# next_pass draws our tint right after it, so the two never fight.
	_tint = StandardMaterial3D.new()
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.albedo_color = Color(1, 1, 1, 0)
	enemy.flash_material.next_pass = _tint


## A hit from an infused hand. Reacts with a different status if it can;
## otherwise starts the status (or restarts its timer).
## Reactions pass can_react = false when they spread a status, so they never chain.
func apply(element: ElementData, push_dir: Vector3, can_react: bool = true) -> void:
	if can_react and _react_wait <= 0.0:
		for partner in _partners_for(element.kind):
			# Use the old status up first, so a reaction can give the target a fresh one
			# (Firestorm sets the target burning again).
			var time_left : float = _time_left[partner.kind]
			clear(partner.kind)
			if Reactions.trigger(partner, element, enemy):
				_react_wait = Reactions.SETTINGS.reaction_cooldown
				return  # The new element went into the reaction, so it never becomes a status.
			# No reaction for this pair (yet): put the old status back as it was.
			_elements[partner.kind] = partner
			_time_left[partner.kind] = time_left
			
	var kind := element.kind
	var is_new := not _elements.has(kind)  # Add this line.
	if kind == ElementData.Kind.FIRE and not _elements.has(kind):
		_burn_wait = element.burn_interval  # First tick comes one interval after catching fire.

	_elements.erase(kind)  # Re-adding moves it to the end, so it counts as newest.
	_elements[kind] = element
	_time_left[kind] = element.duration

	match kind:
		ElementData.Kind.ELECTRO:
			_stun(element)
		ElementData.Kind.AIR:
			_knock_back(element, push_dir)
	
	if is_new:
		SoundFX.play_at(enemy.get_tree(), element.status_sound,
				enemy.global_position + Vector3.UP, element.status_volume_db)
	
	# A direct Water hit splashes onto neighbours. Splashed water (can_react = false)
	# never splashes again, so it can't spread across the map.
	if kind == ElementData.Kind.WATER and can_react:
		_splash(element)

## Soaks every enemy near this one and shows the splash.
func _splash(water: ElementData) -> void:
	if water.splash_radius <= 0.0 or _splash_wait > 0.0:
		return
	_splash_wait = water.splash_cooldown
	var tree := enemy.get_tree()
	var center := enemy.global_position
	ElementFX.burst(tree, center + Vector3.UP, water.color, 20, 4.0, -9.8, 0.06)
	ElementFX.ring(tree, center, water.splash_radius, water.color, 0.25)
	for other in Reactions.enemies_near(tree, center, water.splash_radius):
		if other != enemy:
			other.status.apply(water, Vector3.ZERO, false)  # false: soaks, never reacts or splashes.

func _physics_process(delta: float) -> void:
	_splash_wait -= delta
	_stun_left -= delta
	_stun_immune -= delta
	_knock_wait -= delta
	_chill_left -= delta
	_steam_left -= delta
	
	# keys() hands back a copy, so erasing inside the loop is safe.
	for kind in _time_left.keys():
		_time_left[kind] -= delta
		if _time_left[kind] <= 0.0:
			_time_left.erase(kind)
			_elements.erase(kind)

	_update_tint()
	_update_fx(delta)
	
	if _elements.has(ElementData.Kind.FIRE):
		_burn_wait -= delta
		if _burn_wait <= 0.0:
			var fire : ElementData = _elements[ElementData.Kind.FIRE]
			_burn_wait += fire.burn_interval
			SoundFX.play_at(enemy.get_tree(), fire.burn_tick_sound,
				enemy.global_position + Vector3.UP, fire.burn_tick_volume_db)
			enemy.take_damage(fire.burn_damage)  # Rewarded: a burn kill still drops souls.


func has_status(kind: ElementData.Kind) -> bool:
	return _elements.has(kind)

## Removes a status straight away. Reactions use this to use one up.
func clear(kind: ElementData.Kind) -> void:
	_elements.erase(kind)
	_time_left.erase(kind)

## Stuns for `time`, ignoring the Shocked cooldown. Reactions use this.
func stun_for(time: float) -> void:
	_stun_left = maxf(_stun_left, time)

## The other statuses this enemy has, newest first. These are what a new element can react with.
func _partners_for(kind: ElementData.Kind) -> Array[ElementData]:
	var partners : Array[ElementData] = []
	for element in _elements.values():
		if element.kind != kind:
			partners.push_front(element)  # push_front reverses the order, so newest comes first.
	return partners

func chill_for(time: float) -> void:
	_chill_left = maxf(_chill_left, time)

## The steam cloud calls this a few times a second while the enemy stands in it.
func steam_for(time: float) -> void:
	_steam_left = maxf(_steam_left, time)

## Can't start an attack: blinded by steam.
func is_blinded() -> bool:
	return _steam_left > 0.0

## Enemy multiplies its speed by this. Several slows don't stack: the strongest wins.
func speed_multiplier() -> float:
	var multiplier := 1.0
	if _elements.has(ElementData.Kind.WATER):
		multiplier = _elements[ElementData.Kind.WATER].slow_multiplier
	if _chill_left > 0.0:
		multiplier = minf(multiplier, Reactions.SETTINGS.chill_slow)
	if _steam_left > 0.0:
		multiplier = minf(multiplier, Reactions.SETTINGS.steam_slow)
	return multiplier


## Enemy multiplies its gravity by this.
func gravity_multiplier() -> float:
	if _elements.has(ElementData.Kind.AIR):
		return _elements[ElementData.Kind.AIR].lighten_gravity
	return 1.0


func is_stunned() -> bool:
	return _stun_left > 0.0


func _stun(element: ElementData) -> void:
	if _stun_immune > 0.0:
		return
	_stun_left = element.stun_time
	_stun_immune = element.stun_time + element.stun_cooldown


func _knock_back(element: ElementData, push_dir: Vector3) -> void:
	if _knock_wait > 0.0 or enemy.knockback_taken <= 0.0:
		return
	_knock_wait = element.knockback_cooldown
	var flat := Vector3(push_dir.x, 0.0, push_dir.z).normalized()
	enemy.velocity += (flat * element.knockback_force + Vector3.UP * element.knockback_lift) \
			* enemy.knockback_taken


## Tints the enemy with its newest status's colour, or clears the tint.
## The tint pulses, so it reads as an effect, not as the enemy's own colour.
func _update_tint() -> void:
	var breathe := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
	if _chill_left > 0.0:
		_tint.albedo_color = Color(Reactions.SETTINGS.chill_color, TINT_ALPHA * 1.5 * breathe)
		return
	if _steam_left > 0.0:
		_tint.albedo_color = Color(Reactions.SETTINGS.steam_color, TINT_ALPHA * breathe)
		return
	if _elements.is_empty():
		_tint.albedo_color.a = 0.0
		return
	var newest : ElementData = _elements.values().back()
	_tint.albedo_color = Color(newest.color, TINT_ALPHA * breathe)

## Turns each status's particles on or off to match what the enemy has right now.
func _update_fx(delta: float) -> void:
	_show_status_fx(ElementFX.Look.EMBERS, ElementData.Kind.FIRE)
	_show_status_fx(ElementFX.Look.DRIPS, ElementData.Kind.WATER)
	_show_status_fx(ElementFX.Look.SPARKS, ElementData.Kind.ELECTRO)
	_show_status_fx(ElementFX.Look.SWIRL, ElementData.Kind.AIR)
	_show_fx(ElementFX.Look.FROST, _chill_left > 0.0, Reactions.SETTINGS.chill_color)
	if _fx.has(ElementFX.Look.SWIRL):
		_fx[ElementFX.Look.SWIRL].rotate_y(6.0 * delta)  # The wind spins around the body.
	_update_arcs(delta)
	
## Little arcs jump around a Shocked or stunned enemy: slowly while Shocked,
## fast while actually stunned, so you can see who's frozen.
func _update_arcs(delta: float) -> void:
	if not _elements.has(ElementData.Kind.ELECTRO) and not is_stunned():
		return
	_arc_wait -= delta
	if _arc_wait > 0.0:
		return
	_arc_wait = 0.08 if is_stunned() else 0.3
	var color : Color = Reactions.SETTINGS.conduct_color
	if _elements.has(ElementData.Kind.ELECTRO):
		color = _elements[ElementData.Kind.ELECTRO].color
	var a := enemy.global_position + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 1.8),
			randf_range(-0.4, 0.4))
	var b := a + Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
	Reactions.bolt(enemy.get_tree(), a, b, color, 0.12, 0.03)

func _show_status_fx(look: ElementFX.Look, kind: ElementData.Kind) -> void:
	var element : ElementData = _elements.get(kind)  # null if the enemy doesn't have it.
	_show_fx(look, element != null, element.color if element else Color.WHITE)


func _show_fx(look: ElementFX.Look, on: bool, color: Color) -> void:
	if not _fx.has(look):
		if not on:
			return  # Never needed yet, so don't build it. Most enemies never get most statuses.
		var emitter := ElementFX.status_emitter(look, color)
		enemy.add_child(emitter)
		_fx[look] = emitter
	var emitter : CPUParticles3D = _fx[look]
	if emitter.emitting != on:  # Only when it changes, or it would restart every frame.
		emitter.emitting = on
