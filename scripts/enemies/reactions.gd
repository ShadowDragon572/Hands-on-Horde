## What each element reaction does. StatusEffects calls trigger() when a hit lands
## an element on an enemy that already has a different status.
## Everything here is static, like Blast: call it as Reactions.trigger(...).
class_name Reactions
extends RefCounted

const SETTINGS : ReactionSettings = preload("res://elements/reactions.tres")


## Runs the reaction for this pair on `target`. `first` is the status the enemy had,
## `second` is the element that just hit. Returns false if the pair has no reaction.
static func trigger(first: ElementData, second: ElementData, target: Enemy) -> bool:
	var a := first.kind
	var b := second.kind
	if _is_pair(a, b, ElementData.Kind.WATER, ElementData.Kind.ELECTRO):
		_conduct(target)
	elif _is_pair(a, b, ElementData.Kind.FIRE, ElementData.Kind.ELECTRO):
		_overload(target)
	elif _is_pair(a, b, ElementData.Kind.FIRE, ElementData.Kind.AIR):
		_firestorm(target, first if a == ElementData.Kind.FIRE else second)
	elif _is_pair(a, b, ElementData.Kind.FIRE, ElementData.Kind.WATER):
		_steam(target)
	elif _is_pair(a, b, ElementData.Kind.WATER, ElementData.Kind.AIR):
		_chill(target)
	elif _is_pair(a, b, ElementData.Kind.AIR, ElementData.Kind.ELECTRO):
		_storm(target)
	else:
		return false
	return true


## True if a and b are x and y, in either order.
static func _is_pair(a: ElementData.Kind, b: ElementData.Kind,
		x: ElementData.Kind, y: ElementData.Kind) -> bool:
	return (a == x and b == y) or (a == y and b == x)


# The reactions

## Water + Electro: lightning jumps to every Soaked enemy nearby.
static func _conduct(target: Enemy) -> void:
	var tree := target.get_tree()
	var from := target.global_position + Vector3.UP
	announce(tree, from + Vector3.UP, "CONDUCT", SETTINGS.conduct_color)
	SoundFX.play_at(tree, SETTINGS.conduct_sound, from, SETTINGS.conduct_volume_db)
	ElementFX.flash(tree, from, SETTINGS.conduct_color, 4.0, 10.0)
	
	var hits : Array[Enemy] = [target]
	for enemy in enemies_near(tree, target.global_position, SETTINGS.conduct_radius):
		if enemy != target and enemy.status.has_status(ElementData.Kind.WATER):
			hits.append(enemy)
			bolt(tree, from, enemy.global_position + Vector3.UP, SETTINGS.conduct_color, 0.4, 0.1)
			enemy.status.clear(ElementData.Kind.WATER)
			ElementFX.burst(tree, enemy.global_position + Vector3.UP, SETTINGS.conduct_color,
				12, 4.0, -6.0, 0.05)

	for enemy in hits:
		if enemy != target:
			bolt(tree, from, enemy.global_position + Vector3.UP, SETTINGS.conduct_color)
			enemy.status.clear(ElementData.Kind.WATER)  # The water conducted, so it's used up.
		enemy.status.stun_for(SETTINGS.conduct_stun)
		enemy.take_damage(SETTINGS.conduct_damage)

## Fire + Electro: an explosion that only hurts enemies.
static func _overload(target: Enemy) -> void:
	var tree := target.get_tree()
	announce(tree, target.global_position + Vector3.UP * 2.0, "OVERLOAD", SETTINGS.overload_color)
	SoundFX.play_at(tree, SETTINGS.overload_sound, target.global_position, SETTINGS.overload_volume_db)
	ElementFX.ring(tree, target.global_position, SETTINGS.overload_radius, SETTINGS.overload_color)
	# 0 player damage. rewarded = true, so kills drop souls. No `ignore`, so the target is hit too.
	Blast.detonate(tree, target.global_position, SETTINGS.overload_radius,
			0, SETTINGS.overload_damage, SETTINGS.explosion_scene, true)


## Fire + Air: the wind spreads the fire. Everyone nearby takes a hit and starts Burning.
static func _firestorm(target: Enemy, fire: ElementData) -> void:
	var tree := target.get_tree()
	var center := target.global_position
	announce(tree, center + Vector3.UP * 2.0, "FIRESTORM", SETTINGS.firestorm_color)
	SoundFX.play_at(tree, SETTINGS.firestorm_sound, center, SETTINGS.firestorm_volume_db)
	ElementFX.ring(tree, center, SETTINGS.firestorm_radius, SETTINGS.firestorm_color)
	ElementFX.flash(tree, center, SETTINGS.firestorm_color)
	ElementFX.burst(tree, center + Vector3.UP, SETTINGS.firestorm_color, 40, 8.0, 2.0, 0.1)
	for enemy in enemies_near(tree, center, SETTINGS.firestorm_radius):
		enemy.status.apply(fire, Vector3.ZERO, false)  # false: spreading fire never chains.
		enemy.take_damage(SETTINGS.firestorm_damage)

## Fire + Water: leaves a cloud where enemies are slowed and can't attack.
static func _steam(target: Enemy) -> void:
	var tree := target.get_tree()
	announce(tree, target.global_position + Vector3.UP * 2.0, "STEAM", SETTINGS.steam_color)
	SoundFX.play_at(tree, SETTINGS.steam_sound, target.global_position, SETTINGS.steam_volume_db)
	var cloud := SteamCloud.new()
	cloud.radius = SETTINGS.steam_radius
	cloud.lifetime = SETTINGS.steam_lifetime
	cloud.color = SETTINGS.steam_color
	tree.current_scene.add_child(cloud)
	cloud.global_position = target.global_position

## Water + Air: a freezing gust. Everyone close by nearly stops.
static func _chill(target: Enemy) -> void:
	var tree := target.get_tree()
	var center := target.global_position
	announce(tree, center + Vector3.UP * 2.0, "CHILL", SETTINGS.chill_color)
	SoundFX.play_at(tree, SETTINGS.chill_sound, center, SETTINGS.chill_volume_db)
	ElementFX.ring(tree, center, SETTINGS.chill_radius, SETTINGS.chill_color)
	ElementFX.flash(tree, center, SETTINGS.chill_color, 3.0)
	ElementFX.burst(tree, center + Vector3.UP, SETTINGS.chill_color, 30, 5.0, -9.8, 0.07)
	for enemy in enemies_near(tree, center, SETTINGS.chill_radius):
		enemy.status.chill_for(SETTINGS.chill_time)

## Air + Electro: a vortex pulls enemies in, then lightning strikes the middle.
static func _storm(target: Enemy) -> void:
	var tree := target.get_tree()
	var center := target.global_position
	announce(tree, center + Vector3.UP * 2.0, "STORM", SETTINGS.storm_color)
	SoundFX.play_at(tree, SETTINGS.storm_pull_sound, center, SETTINGS.storm_pull_volume_db)
	ElementFX.vortex(tree, center, SETTINGS.storm_pull_radius, SETTINGS.storm_color,
		SETTINGS.storm_delay)
		
	for enemy in enemies_near(tree, center, SETTINGS.storm_pull_radius):
		if enemy == target or enemy.knockback_taken <= 0.0:
			continue  # The mortar stays put, same as with Air knockback.
		var to_center := center - enemy.global_position
		to_center.y = 0.0
		enemy.velocity += (to_center * SETTINGS.storm_pull_strength
				+ Vector3.UP * SETTINGS.storm_lift) * enemy.knockback_taken

	# false: the timer pauses with the game, so pausing mid-storm doesn't skip the strike.
	tree.create_timer(SETTINGS.storm_delay, false).timeout.connect(
			func(): _storm_strike(tree, center))


static func _storm_strike(tree: SceneTree, center: Vector3) -> void:
	SoundFX.play_at(tree, SETTINGS.storm_strike_sound, center, SETTINGS.storm_strike_volume_db)
	ElementFX.ring(tree, center, SETTINGS.storm_strike_radius, SETTINGS.storm_color)
	ElementFX.flash(tree, center, SETTINGS.storm_color, 10.0, 14.0, 0.4)
	ElementFX.burst(tree, center + Vector3.UP * 0.5, SETTINGS.storm_color, 20, 6.0, -6.0, 0.05)
	
	var sky := center + Vector3.UP * 10.0
	for enemy in enemies_near(tree, center, SETTINGS.storm_strike_radius):
		bolt(tree, sky, enemy.global_position + Vector3.UP, SETTINGS.storm_color, 0.8, 0.15)
		enemy.status.stun_for(SETTINGS.storm_stun)
		enemy.take_damage(SETTINGS.storm_damage)

# Shared helpers

## Every living enemy within `radius` of `center`.
static func enemies_near(tree: SceneTree, center: Vector3, radius: float) -> Array[Enemy]:
	var found : Array[Enemy] = []
	for enemy in tree.get_nodes_in_group("enemies"):
		if not enemy.is_dead and center.distance_to(enemy.global_position) <= radius:
			found.append(enemy)
	return found


## The reaction's name floats up over the enemy and fades.
static func announce(tree: SceneTree, pos: Vector3, text: String, color: Color) -> void:
	if not SETTINGS.show_names:
		return
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 72
	label.outline_size = 14
	label.pixel_size = 0.01
	label.modulate = color
	label.no_depth_test = true    # Drawn over enemies, so a crowd can't hide it.
	label.scale = Vector3.ONE * 1.6
	tree.current_scene.add_child(label)
	label.global_position = pos

	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "global_position:y", pos.y + 1.0, 0.8).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.4)
	tween.tween_property(label, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK)
	tween.chain().tween_callback(label.queue_free)


## A jagged lightning bolt from `from` to `to` that flickers out in a fifth of a second.
static func bolt(tree: SceneTree, from: Vector3, to: Vector3, color: Color,
		jitter: float = 0.3, thickness: float = 0.06) -> void:
	const SEGMENTS := 4
	var points : Array[Vector3] = [from]
	for i in range(1, SEGMENTS):
		var point := from.lerp(to, float(i) / SEGMENTS)
		point += Vector3(randf_range(-jitter, jitter), randf_range(-jitter, jitter), randf_range(-jitter, jitter))
		points.append(point)
	points.append(to)
	for i in SEGMENTS:
		_bolt_segment(tree, points[i], points[i + 1], color, thickness)


static func _bolt_segment(tree: SceneTree, a: Vector3, b: Vector3, color: Color, thickness: float) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		return
	var box := BoxMesh.new()
	box.size = Vector3(thickness, thickness, length)  # Long along Z, which look_at() points at b.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD  # Adds light, so it glows.
	mat.albedo_color = color
	box.material = mat

	var segment := MeshInstance3D.new()
	segment.mesh = box
	segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.current_scene.add_child(segment)
	segment.global_position = (a + b) / 2.0
	# look_at() can't use UP as "up" when the bolt itself points straight up or down.
	var dir := (b - a) / length
	segment.look_at(b, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)

	var tween := segment.create_tween()
	tween.tween_property(segment, "transparency", 1.0, 0.2)
	tween.tween_callback(segment.queue_free)


## A glowing ball that grows to `radius` and fades. Shows the area a reaction covered.
static func pulse(tree: SceneTree, center: Vector3, radius: float, color: Color) -> void:
	var sphere := SphereMesh.new()  # Radius 1, so scale = radius.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # Still visible when you're inside it.
	mat.albedo_color = Color(color, 0.5)
	sphere.material = mat

	var ball := MeshInstance3D.new()
	ball.mesh = sphere
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.current_scene.add_child(ball)
	ball.global_position = center + Vector3.UP
	ball.scale = Vector3.ONE * 0.2

	var tween := ball.create_tween().set_parallel(true)
	tween.tween_property(ball, "scale", Vector3.ONE * radius, 0.3) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(ball, "transparency", 1.0, 0.3)
	tween.chain().tween_callback(ball.queue_free)
