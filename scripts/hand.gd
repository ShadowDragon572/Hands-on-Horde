## One hand on screen. Holds a weapon, fires it, reloads it and animates it.
## You'll have two of these under the camera: HandLeft and HandRight.
## The whole hand (arm + weapon) moves together, so recoil and reload
## tweens move this node itself.
class_name Hand
extends Node3D

const GLOW_SHADER = preload("res://materials/shaders/element_glow.gdshader")

signal weapon_changed(weapon: WeaponData)
signal ammo_changed(current: int, max_ammo: int, reserve: int)
signal reload_started(duration: float)
signal reload_finished
signal element_changed(element: ElementData, tier: int)

enum Slot { LEFT, RIGHT }

@export var side : Slot = Slot.RIGHT
## Seconds to raise a weapon after equipping it. You can't fire during this.
@export var draw_time : float = 0.2

@export_group("Element")
## The element infused into this hand. Pedestals set it, or set it here to test.
@export var element : ElementData
## 1 to 3. Only Tier I is sold for now.
@export var element_tier : int = 1
## How bright the hand and weapon glow when infused. 0 turns the glow off.
@export_range(0.0, 2.0) var glow_strength : float = 1.0
## Where the hand particles sit, relative to Pivot. Nudge it until they're on the fist.
@export var fx_offset : Vector3 = Vector3.ZERO

@export_group("Arm Animations (optional)")
## The AnimationPlayer that came with your arms model. Leave empty to use tweens only.
@export var arm_animations : AnimationPlayer
@export var anim_idle : StringName = &"idle"
@export var anim_fire : StringName = &"fire"
@export var anim_reload : StringName = &"reload"
@export var anim_swing : StringName = &"swing"

## Seconds without swinging before the combo starts over with a forehand.
@export var combo_reset_time : float = 0.7
var _last_swing_ms : int = 0


var player # The player script. Set by the player in _ready().
var weapon : WeaponData
var is_reloading : bool = false
var _glow : ShaderMaterial  # Made once, then reused for every weapon this hand holds.
var _hand_fx : CPUParticles3D

var _view : Node3D        # The weapon model we spawned.
var _muzzle : Node3D
var _muzzle_flash : OmniLight3D
var _cooldown : float = 0.0
var _reload_token : int = 0 # Bumps on every equip, so an old reload can tell it was cancelled.
var _tween : Tween
var _rest_position : Vector3
var _rest_rotation : Vector3
var _rest_scale : Vector3   # Holding a scaled weapon's LeftGrip copies its scale, so we reset this too.
var _supporting : Hand      # The hand whose two-handed weapon we're helping hold.
var _backhand : bool = false # Remembers which way the last swing went

@onready var pivot: Node3D = $Pivot
@onready var weapon_socket: Node3D = $Pivot/WeaponSocket
@onready var fire_sound : AudioStreamPlayer = $FireSound
@onready var reload_sound : AudioStreamPlayer = $ReloadSound
@onready var impact_sound: AudioStreamPlayer = $ImpactSound


func _ready() -> void:
	_rest_position = position
	_rest_rotation = rotation
	_rest_scale = scale
	visible = false
	_update_glow()

func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)

	# Helping hold a two-handed weapon: stick to its LeftGrip marker.
	if _supporting:
		var grip := _supporting.get_grip()
		if grip:
			global_transform = grip.global_transform.orthonormalized() * pivot.transform.inverse()
			scale = _rest_scale
	
	if _hand_fx and element and element.kind == ElementData.Kind.AIR:
		_hand_fx.rotate_y(6.0 * delta)

# Equipping

func equip(new_weapon: WeaponData) -> void:
	_reload_token += 1
	is_reloading = false
	if _tween:
		_tween.kill()

	if _view:
		_view.queue_free()
	_view = null
	_muzzle = null
	_muzzle_flash = null

	weapon = new_weapon
	visible = weapon != null
	position = _rest_position
	rotation = _rest_rotation
	_backhand = false
	
	if weapon:
		if weapon.viewmodel:
			_view = weapon.viewmodel.instantiate()
			weapon_socket.add_child(_view)
			_muzzle = _view.get_node_or_null("Muzzle")
			_muzzle_flash = _view.get_node_or_null("Muzzle/MuzzleFlash")
		# Always overwrite, so a weapon with no sound doesn't keep the last weapon's.
		fire_sound.stream = weapon.fire_sound
		fire_sound.volume_db = weapon.fire_volume_db
		reload_sound.stream = weapon.reload_sound
		impact_sound.stream = weapon.hit_sound
		impact_sound.volume_db = weapon.hit_volume_db
		if weapon.kind == WeaponData.Kind.GUN:
			if weapon.reserve_ammo < 0:
				weapon.reserve_ammo = weapon.max_reserve
			if weapon.current_ammo < 0:
				weapon.current_ammo = magazine_size()
		_play_draw()
	
	_update_glow()
	_update_hand_fx()
	weapon_changed.emit(weapon)
	emit_ammo()


## Call with the right hand to make this (left) hand help hold its two-handed weapon.
## Call with null to go back to normal.
func support(other: Hand) -> void:
	_supporting = other
	if other:
		visible = other.get_grip() != null
	else:
		position = _rest_position
		rotation = _rest_rotation
		scale = _rest_scale
		visible = weapon != null
	_update_glow()
	_update_hand_fx()
	
## The spot where the other hand should grab this hand's weapon, if it has one.
func get_grip() -> Node3D:
	if _view == null:
		return null
	return _view.get_node_or_null("LeftGrip")


func magazine_size() -> int:
	if weapon == null:
		return 0
	return weapon.magazine_size + player.magazine_bonus

## A pedestal calls this. Replaces whatever element the hand had.
func infuse(new_element: ElementData, tier: int = 1) -> void:
	element = new_element
	element_tier = tier
	element_changed.emit(element, element_tier)
	_update_glow()
	_update_hand_fx()
	
## The element this hand shows right now. A hand that's only supporting a two-handed
## weapon shows nothing, because only the right hand's element counts then.
func _shown_element() -> ElementData:
	return null if _supporting else element

## Sets up every mesh under Pivot (the arm and the current weapon): the element glow, and no shadows.
## Called after anything that changes the weapon, the element, or supporting.
func _update_glow() -> void:
	var shown := _shown_element()
	var overlay : ShaderMaterial = null
	if shown:
		if _glow == null:
			_glow = ShaderMaterial.new()
			_glow.shader = GLOW_SHADER
		_glow.set_shader_parameter("glow_color", shown.color)
		_glow.set_shader_parameter("style", shown.kind)
		_glow.set_shader_parameter("strength", glow_strength)
		overlay = _glow
	for mesh in pivot.find_children("*", "GeometryInstance3D", true, false):
		mesh.material_overlay = overlay
		# View model meshes never cast shadows: they're scaled for the camera, not the world.
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Swaps the hand's particles to match the shown element (or removes them).
func _update_hand_fx() -> void:
	if _hand_fx:
		_hand_fx.queue_free()
		_hand_fx = null
	var shown := _shown_element()
	if shown == null:
		return
	_hand_fx = ElementFX.hand_emitter(ElementFX.look_for(shown.kind), shown.color)
	pivot.add_child(_hand_fx)
	_hand_fx.position = fx_offset

# Firing

## Called every frame the fire button is held. `just_pressed` is true on the first frame.
func try_fire(just_pressed: bool) -> void:
	if weapon == null or is_reloading or _cooldown > 0.0:
		return
	if not weapon.automatic and not just_pressed:
		return

	if weapon.kind == WeaponData.Kind.MELEE:
		_swing()
		return

	if weapon.current_ammo <= 0:
		reload()
		return

	_cooldown = 1.0 / maxf(weapon.fire_rate, 0.01)
	weapon.current_ammo -= 1
	emit_ammo()

	var from := _muzzle.global_position if _muzzle else global_position
	player.fire_hitscan(weapon, from, self)
	fire_sound.play()
	_flash_muzzle()
	_play_recoil()

	if weapon.current_ammo <= 0:
		reload()


func _swing() -> void:
	_cooldown = weapon.swing_time
	
	var hit_at : float
	match weapon.melee_style: # Plays corresponding animation, returns when a hit should register
		WeaponData.MeleeStyle.JAB:
			hit_at = _play_jab()
		WeaponData.MeleeStyle.SLAM:
			hit_at = _play_slam()
		_:
			hit_at = _play_swing()
		
	fire_sound.play() # A melee weapon's fire_sound is its swing sound.
	
	var token := _reload_token
	# The hit lands partway through the swing, not the moment you click.
	await get_tree().create_timer(weapon.swing_time * hit_at, false).timeout
	if token == _reload_token: # Still holding the same weapon?
		var hits : int = player.melee_hit(weapon, self)
		if hits > 0: # Play the weapon's hit sound when at least 1 enemy is hit
			impact_sound.play()
			get_tree().call_group("camera_shake", "add_trauma", weapon.hit_shake)
			_hit_stop(weapon.hit_stop)

func _hit_stop(duration: float) -> void:
	if duration <= 0.0 or _tween == null:
		return
	_tween.pause()
	_cooldown += duration  # so the freeze doesn't eat into the recovery
	await get_tree().create_timer(duration, false).timeout
	if _tween and _tween.is_valid():  # a weapon swap may have killed it meanwhile
		_tween.play()

func _flash_muzzle() -> void:
	if _muzzle_flash == null:
		return
	_muzzle_flash.light_energy = 3.0
	create_tween().tween_property(_muzzle_flash, "light_energy", 0.0, 0.06)


# Reloading

func reload() -> void:
	if weapon == null or weapon.kind != WeaponData.Kind.GUN:
		return
	if is_reloading or weapon.current_ammo >= magazine_size():
		return
	if weapon.reserve_ammo <= 0: # Weapon's reserve ammo is empty so can't reload
		return
	
	is_reloading = true
	var token := _reload_token
	var time : float = weapon.reload_time * player.reload_time_multiplier
	reload_started.emit(time)
	reload_sound.play()
	_play_reload(time)

	await get_tree().create_timer(time, false).timeout
	if token != _reload_token:
		return # Weapon was swapped out mid-reload. The old one keeps its old ammo.
	
	var ammo_missing := magazine_size() - weapon.current_ammo
	# Either give amount to fill magazine or if not enough reserve, use what is left of it
	var reload_amount = mini(ammo_missing, weapon.reserve_ammo)
	weapon.current_ammo += reload_amount
	weapon.reserve_ammo -= reload_amount
	is_reloading = false
	emit_ammo()
	reload_finished.emit()
	

func emit_ammo() -> void:
	if weapon and weapon.kind == WeaponData.Kind.GUN:
		ammo_changed.emit(weapon.current_ammo, magazine_size(), weapon.reserve_ammo)
	else:
		ammo_changed.emit(-1, -1, -1)


func refill() -> void:
	weapon.current_ammo = magazine_size()
	weapon.reserve_ammo = weapon.max_reserve
	emit_ammo()

# Returns if the magazine and reserve are maxed out
func is_full() -> bool:
	return weapon.current_ammo >= magazine_size() and weapon.reserve_ammo >= weapon.max_reserve

# Animation (tweens move the whole hand; arm clips play on top if you have them)

func _play_draw() -> void:
	_cooldown = draw_time
	position = _rest_position + Vector3(0.0, -0.35, 0.0)
	_tween = create_tween()
	_step(_rest_position, _rest_rotation, draw_time, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	_play_clip(anim_idle)


func _play_recoil() -> void:
	if _tween:
		_tween.kill()

	var kick_rotation := _rest_rotation + weapon.recoil_climb * PI / 180.0
	kick_rotation.y += deg_to_rad(randf_range(-weapon.recoil_random, weapon.recoil_random))
	kick_rotation.z += deg_to_rad(randf_range(-weapon.recoil_random, weapon.recoil_random))

	_tween = create_tween()
	_step(_rest_position + weapon.recoil_kick, kick_rotation,
		0.03, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_step(_rest_position, _rest_rotation,
		weapon.recoil_recover_time, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	_play_clip(anim_fire)


func _play_reload(time: float) -> void:
	if _tween:
		_tween.kill()

	var tilt := weapon.reload_tilt * PI / 180.0
	if side == Slot.LEFT:
		# Mirror the twist and roll so the left hand tilts outward too.
		tilt.y = -tilt.y
		tilt.z = -tilt.z
	var dip := Vector3(0.0, -weapon.reload_dip, 0.0)

	_tween = create_tween()
	# Drop quickly, then settle into the pose
	_step(_rest_position + dip, _rest_rotation + tilt,
		time * 0.25, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	# Slow sway while the magazine is swapped
	_step(_rest_position + dip * 0.9, _rest_rotation + tilt * 1.25,
		time * 0.45, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	# Snap back with a small overshoot
	_step(_rest_position, _rest_rotation,
		time * 0.30, Tween.TRANS_BACK, Tween.EASE_OUT)
	_play_clip(anim_reload)


func _play_swing() -> float:
	if _tween:
		_tween.kill()

	var s := 1.0 if side == Slot.RIGHT else -1.0   # true mirror: left vs right hand
	
	if Time.get_ticks_msec() - _last_swing_ms > combo_reset_time * 1000.0:
		_backhand = false
	
	var wind_pos : Vector3
	var wind_rot : Vector3
	var slash_pos : Vector3
	var slash_rot : Vector3

	if _backhand:
		wind_pos  = Vector3(-0.4 * s, 0.05, 0.0)
		wind_rot  = Vector3(34.0, 7.0 * s, 47.0 * s) * PI / 180
		slash_pos = Vector3(0.2 * s, -0.1, -0.15)
		slash_rot = Vector3(12.0, -117.0 * s, 60.0 * s) * PI / 180
	else:
		wind_pos  = Vector3(0.1 * s, 0.1, 0.05)
		wind_rot  = Vector3(46.0, 1 * s, -30.0 * s) * PI / 180
		slash_pos = Vector3(-0.25 * s, -0.1, -0.15)
		slash_rot = Vector3(-9, 70.0 * s, -45 * s)  * PI / 180
	
	# Timing
	var t := weapon.swing_time
	var wind := 0.3
	var slash := 0.2
	var recover := 1.0 - wind - slash    # whatever is left, so the total is always 1.0

	_tween = create_tween()
	
	_step(_rest_position + wind_pos, wind_rot,
		t * wind, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_step(_rest_position + slash_pos, slash_rot, 
		t * slash, Tween.TRANS_EXPO, Tween.EASE_IN)
	_step(_rest_position, _rest_rotation, t * recover, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	_play_clip(anim_swing)
	
	_backhand = not _backhand # Flips the backhand combo
	_last_swing_ms = Time.get_ticks_msec()
	
	return wind + slash # the hit lands the moment the slash step ends

func _play_jab() -> float:
	if _tween:
		_tween.kill()

	# Timing
	var t := weapon.swing_time
	var wind := 0.3
	var strike := 0.2
	var recover := 1.0 - wind - strike    # whatever is left, so the total is always 1.0
	
	_tween = create_tween()

	# 1. Pull back: a little toward you (+Z) and down (-Y), gently.
	_step(_rest_position + Vector3(0.0, -0.03, 0.08), _rest_rotation,
		t * wind, Tween.TRANS_QUAD, Tween.EASE_OUT)

	# 2. Punch: far forward (-Z), fast, snapping at the end.
	_step(_rest_position + Vector3(0.0, 0.0, -0.35), _rest_rotation,
		t * strike, Tween.TRANS_EXPO, Tween.EASE_IN)

	# 3. Return to rest, slowing down as it arrives.
	_step(_rest_position, _rest_rotation,
		t * recover, Tween.TRANS_CUBIC, Tween.EASE_OUT)

	_play_clip(anim_swing)
	
	return wind + strike # the hit lands the moment the jab strike step ends

func _play_slam() -> float:
	if _tween:
		_tween.kill()
	
	# Timing
	var t := weapon.swing_time
	var wind := 0.35
	var hold := 0.10
	var strike := 0.12
	var recover := 1.0 - wind - hold - strike   # whatever is left, so the total is always 1.0
	
	_tween = create_tween()
	
	var across := 1.0 if side == Slot.RIGHT else -1.0
	var raised_pos := _rest_position + Vector3(0.05 * across, 0.15, 0.15)
	var raised_rot := _rest_rotation + Vector3(deg_to_rad(45.0), 0.0, 0.0)

	_step(raised_pos, raised_rot, t * wind, Tween.TRANS_QUAD, Tween.EASE_OUT)  # wind up
	_step(raised_pos, raised_rot, t * hold, Tween.TRANS_LINEAR, Tween.EASE_IN) # hold
	_step(_rest_position + Vector3(-0.15 * across, -0.35, -0.3),
		_rest_rotation + Vector3(deg_to_rad(-100.0), 0.0, 0.0),
		t * strike, Tween.TRANS_EXPO, Tween.EASE_IN)                             # slam
	_step(_rest_position, _rest_rotation, t * recover, Tween.TRANS_BACK, Tween.EASE_OUT) # recover
	
	return wind + hold + strike   # the hit lands the moment the slam step ends

func _step(pos: Vector3, rot: Vector3, time: float,
		trans: Tween.TransitionType, ease_type: Tween.EaseType) -> void:
	_tween.tween_property(self, "position", pos, time).set_trans(trans).set_ease(ease_type)
	_tween.parallel().tween_property(self, "rotation", rot, time).set_trans(trans).set_ease(ease_type)


func _play_clip(clip: StringName) -> void:
	if arm_animations and arm_animations.has_animation(clip):
		arm_animations.stop()
		arm_animations.play(clip)
