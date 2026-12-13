@tool
extends Interactable

class_name WeaponBuy

@export var left_icon : Texture2D
@export var right_icon : Texture2D

@export var icon_size : int = 28

@export var weapon: WeaponData: set = _set_weapon

@export_group("Floating Animation")
@export var bob_height: float = 0.1
@export var bob_speed: float = 2.0
@export var spin_speed: float = 1.0

@export_group("Attention")
## A beam of light fades in above the pedestal when the player is closer than this.
@export var beam_range: float = 25.0
@export var beam_height: float = 25.0
## Alpha is how see-through the beam is. Keep it low; the beam adds light on top of the scene.
@export var beam_color: Color = Color(0.85, 0.45, 1.0, 0.35)
## The light swells between its normal energy and this many times brighter, forever.
@export var light_swell: float = 2.0
## Seconds for one swell up (and the same back down).
@export var swell_time: float = 1.0

@onready var weapon_holder: Marker3D = %WeaponHolder
@onready var buy_sound: AudioStreamPlayer = %BuySound
@onready var ammo_sound: AudioStreamPlayer = %AmmoSound
@onready var fail_sound: AudioStreamPlayer = %FailSound
@onready var omni_light: OmniLight3D = $OmniLight3D

var _player: Player
var beam: MeshInstance3D
var beam_on := false
var beam_tween: Tween

## Every pedestal shares this (static), so the both-hands tip shows once per session.
static var both_hands_tip_shown := false

var display_model: Node3D
var _time: float
var start_y: float

func _set_weapon(value: WeaponData) -> void:
	weapon = value
	if not is_node_ready(): return
	_show_weapon()

func _show_weapon():
	if display_model:
		display_model.queue_free()
	
	if weapon and weapon.viewmodel != null:
		display_model = weapon.viewmodel.instantiate()
		weapon_holder.add_child(display_model)
		display_model.scale *= weapon.pedestal_scale
		var meshes := display_model.find_children("*", "GeometryInstance3D")
		if display_model is GeometryInstance3D:
			meshes.append(display_model)
		for mesh in meshes:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
func _ready() -> void:
	_show_weapon()
	start_y = weapon_holder.position.y
	if weapon:
		start_y += weapon.pedestal_height
		# Only in the running game: in the editor this would add nodes to the scene you're editing.
		if Engine.is_editor_hint(): return
		_build_beam()
		_start_light_swell()
	
func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_time += delta
	weapon_holder.position.y  = start_y + sin(_time * bob_speed) * bob_height
	weapon_holder.rotate_y(spin_speed * delta)
	_update_beam()

## A tall, see-through cylinder standing on the pedestal.
func _build_beam() -> void:
	beam = MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.15
	mesh.bottom_radius = 0.35
	mesh.height = beam_height
	mesh.cap_top = false
	mesh.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD  # Adds light, so it glows.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED    # Draw the inside too.
	mat.albedo_color = beam_color
	mesh.material = mat
	beam.mesh = mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The cylinder's origin is its middle, so lift it by half its height.
	beam.position.y = 0.6 + beam_height / 2.0
	beam.transparency = 1.0  # Hidden until the player comes close.
	add_child(beam)


## Loops the light's energy up and down. set_loops() with no number repeats forever.
func _start_light_swell() -> void:
	var base := omni_light.light_energy
	var tween := create_tween().set_loops()
	tween.tween_property(omni_light, "light_energy", base * light_swell, swell_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(omni_light, "light_energy", base, swell_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Fades the beam in when the player walks into range, and out when they leave.
func _update_beam() -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null: return
	var near := global_position.distance_to(_player.global_position) < beam_range
	if near == beam_on:
		return  # Nothing changed, so don't restart the fade every frame.
	beam_on = near
	if beam_tween:
		beam_tween.kill()
	beam_tween = create_tween()
	beam_tween.tween_property(beam, "transparency", 0.0 if near else 1.0, 0.4)

## What pressing this hand's key would do: "Buy 500", "Ammo 100", "Ammo full" or "Owned".
func _hand_status(player: Player, side: Hand.Slot) -> String:
	var hand : Hand = player.loadout.held_in(side, weapon)
	if hand == null:
		return "Buy %d" % weapon.cost
	if weapon.kind == WeaponData.Kind.MELEE:
		return "Owned"
	if hand.is_full():
		return "Ammo full"
	return "Ammo %d" % weapon.refill_cost


func _icon(tex: Texture2D) -> String:
	return "[img=%dx%d]%s[/img]" % [icon_size, icon_size, tex.resource_path]


## A key in brackets. [lb] and [rb] print literal brackets, so "[F]" isn't read as a BBCode tag.
func _key(action: String) -> String:
	return "[color=#ffd56b][lb]%s[rb][/color]" % UIKit.key_text(action)


func get_prompt() -> String:
	if weapon == null:  # Pedestal not set up yet.
		return ""
	var player : Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return "%s - %d souls" % [weapon.display_name, weapon.cost]

	if weapon.two_handed:
		# Two-handed weapons only use the right-hand key, but fill both hands.
		return "%s\n%s%s %s %s" % [weapon.display_name, _icon(left_icon), _icon(right_icon),
				_key("interact"), _hand_status(player, Hand.Slot.RIGHT)]

	# Left first, so the prompt matches where your hands are on screen.
	var left := "%s %s %s" % [_icon(left_icon), _key("interact_alt"), _hand_status(player, Hand.Slot.LEFT)]
	var right := "%s %s %s" % [_key("interact"), _hand_status(player, Hand.Slot.RIGHT), _icon(right_icon)]
	return "%s\n%s        %s" % [weapon.display_name, left, right]



func interact(player : Player) -> void:
	_buy(player, Hand.Slot.RIGHT)
func interact_alt(player : Player) -> void:
	_buy(player, Hand.Slot.LEFT)
	
func _buy(player : Player, side : Hand.Slot):
	if weapon == null: return
	
	var hand : Hand = player.loadout.held_in(side, weapon)
	
	if hand:
		if hand.is_full():
			fail_sound.play()
			print("Ammo full")
		else:
			if player.spend_souls(weapon.refill_cost):
				hand.refill()
				ammo_sound.play()
			else:
				fail_sound.play()
				print("Not Enough Souls")
	else:
		if player.spend_souls(weapon.cost):
			player.loadout.equip(side, weapon)
			buy_sound.play()
			_show_both_hands_tip()
		else:
			fail_sound.play()
			print("Not Enough Souls")

## The first time a one-handed weapon is bought, explain that each hand buys separately.
func _show_both_hands_tip() -> void:
	if both_hands_tip_shown or weapon.two_handed:
		return
	both_hands_tip_shown = true
	var tip := "Tip: each hand holds its own weapon.  [%s] buys for your right hand, [%s] for your left." \
			% [UIKit.key_text("interact"), UIKit.key_text("interact_alt")]
	get_tree().call_group("hint", "show_hint", tip)
