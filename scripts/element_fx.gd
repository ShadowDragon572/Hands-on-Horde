## Particle effects for element statuses and reactions, all built in code.
## Static, like Blast: call it as ElementFX.ring(get_tree(), position, 4.0, Color.RED).
class_name ElementFX
extends RefCounted

## The looping effect each status shows on an enemy.
enum Look { EMBERS, DRIPS, SPARKS, SWIRL, FROST }


## A looping emitter for one status. StatusEffects adds it to the enemy once,
## then just turns it on and off.
static func status_emitter(look: Look, color: Color) -> CPUParticles3D:
	var p : CPUParticles3D
	match look:
		Look.EMBERS:
			p = _particles(color, Vector3.ONE * 0.08, 16, 0.7)
			_body_box(p)
			p.direction = Vector3.UP
			p.spread = 20.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.5
			p.gravity = Vector3(0, 3.0, 0)  # Heat rises.
			p.local_coords = false  # Embers stay where they were made, so a runner leaves a trail.
		Look.DRIPS:
			p = _particles(color, Vector3(0.03, 0.14, 0.03), 12, 0.5)
			_body_box(p)
			p.direction = Vector3.DOWN
			p.spread = 5.0
			p.initial_velocity_max = 0.5
			p.gravity = Vector3(0, -9.8, 0)
			p.particle_flag_align_y = true  # Long side points the way it falls.
			p.local_coords = false
		Look.SPARKS:
			p = _particles(color, Vector3(0.02, 0.12, 0.02), 10, 0.25)
			_body_box(p)
			p.spread = 180.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 4.0
			p.gravity = Vector3(0, -6.0, 0)
			p.particle_flag_align_y = true
			p.local_coords = false
		Look.SWIRL:
			p = _particles(color, Vector3.ONE * 0.06, 18, 0.8)
			# A ring around the body instead of a box. StatusEffects spins the emitter,
			# and local_coords = true makes the specks spin with it.
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			p.emission_ring_axis = Vector3.UP
			p.emission_ring_radius = 0.75
			p.emission_ring_inner_radius = 0.6
			p.emission_ring_height = 1.6
			p.direction = Vector3.UP
			p.spread = 0.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.0
			p.gravity = Vector3.ZERO
			p.local_coords = true
		Look.FROST:
			p = _particles(color, Vector3.ONE * 0.06, 14, 1.0)
			_body_box(p)
			p.direction = Vector3.DOWN
			p.spread = 40.0
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.5
			p.gravity = Vector3(0, -1.0, 0)  # Drifts, doesn't drop.
			p.local_coords = false
	p.position.y = 1.0  # The middle of the body: an enemy's position is at its feet.
	return p

## Which status look belongs to which element.
static func look_for(kind: ElementData.Kind) -> Look:
	match kind:
		ElementData.Kind.FIRE:
			return Look.EMBERS
		ElementData.Kind.WATER:
			return Look.DRIPS
		ElementData.Kind.AIR:
			return Look.SWIRL
	return Look.SPARKS


## The same effect as on enemies, shrunk to fit a hand, and moving with it.
static func hand_emitter(look: Look, color: Color) -> CPUParticles3D:
	const SHRINK := 0.2
	var p := status_emitter(look, color)
	(p.mesh as BoxMesh).size *= 0.4
	p.emission_box_extents *= SHRINK
	p.emission_ring_radius *= SHRINK
	p.emission_ring_inner_radius *= SHRINK
	p.emission_ring_height *= SHRINK
	p.initial_velocity_min *= SHRINK
	p.initial_velocity_max *= SHRINK
	p.gravity *= SHRINK
	p.amount = maxi(p.amount / 2, 4)
	p.local_coords = true  # Stays with the hand as you turn.
	p.position = Vector3.ZERO
	p.emitting = true
	return p


## A one-off spray of particles from `pos` that frees itself. Like your impact sparks.
## Positive `gravity` makes them rise (flames), negative makes them fall (shards).
static func burst(tree: SceneTree, pos: Vector3, color: Color, amount: int = 24,
		speed: float = 6.0, gravity: float = -9.8, size: float = 0.08) -> void:
	var p := _particles(color, Vector3.ONE * size, amount, 0.6)
	p.one_shot = true
	p.explosiveness = 1.0  # All at once.
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.local_coords = false
	tree.current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.emitting = true


## A flat ring on the ground that grows to `radius` and fades, so you see exactly
## how far a reaction reached.
static func ring(tree: SceneTree, center: Vector3, radius: float, color: Color,
		time: float = 0.35) -> void:
	var torus := TorusMesh.new()  # Lies flat, like a donut on a table.
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color, 0.8)
	torus.material = mat

	var mesh := MeshInstance3D.new()
	mesh.mesh = torus
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.current_scene.add_child(mesh)
	mesh.global_position = center + Vector3.UP * 0.15
	mesh.scale = Vector3(0.1, 0.05, 0.1)  # Torus radius is 1, so scale = metres.

	var tween := mesh.create_tween().set_parallel(true)
	tween.tween_property(mesh, "scale", Vector3(radius, 0.3, radius), time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(mesh, "transparency", 1.0, time).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(mesh.queue_free)


## A short burst of real light. On a dark level, light is the most readable effect there is.
static func flash(tree: SceneTree, pos: Vector3, color: Color, energy: float = 6.0,
		light_range: float = 8.0, time: float = 0.3) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	tree.current_scene.add_child(light)
	light.global_position = pos + Vector3.UP
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, time)
	tween.tween_callback(light.queue_free)


## Specks that spiral in toward `center` for `time` seconds. Storm's pull.
static func vortex(tree: SceneTree, center: Vector3, radius: float, color: Color,
		time: float) -> void:
	var p := _particles(color, Vector3.ONE * 0.08, 40, 0.6)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius
	p.emission_ring_inner_radius = radius * 0.8
	p.emission_ring_height = 1.0
	p.direction = Vector3.UP
	p.spread = 0.0
	# Negative radial acceleration pulls toward the emitter's centre.
	p.radial_accel_min = -radius * 4.0
	p.radial_accel_max = -radius * 3.0
	p.gravity = Vector3(0, 2.0, 0)
	p.local_coords = true  # So spinning the emitter spins the specks.
	tree.current_scene.add_child(p)
	p.global_position = center + Vector3.UP * 0.5
	p.emitting = true

	var spin := p.create_tween()
	spin.tween_property(p, "rotation:y", TAU * 1.5, time + p.lifetime)
	var life := p.create_tween()
	life.tween_interval(time)
	life.tween_callback(func(): p.emitting = false)
	life.tween_interval(p.lifetime)  # Let the last specks finish.
	life.tween_callback(p.queue_free)


## The base every particle effect here starts from: small glowing boxes that shrink as they die.
static func _particles(color: Color, size: Vector3, amount: int,
		lifetime: float) -> CPUParticles3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # Glows, ignores lighting.
	mat.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat

	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))

	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = lifetime
	p.scale_amount_curve = shrink
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p


## Spawn particles anywhere in a body-sized box.
static func _body_box(p: CPUParticles3D) -> void:
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.35, 0.7, 0.35)
