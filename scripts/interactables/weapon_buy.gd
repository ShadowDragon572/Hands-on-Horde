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

@onready var weapon_holder: Marker3D = %WeaponHolder
@onready var buy_sound: AudioStreamPlayer = %BuySound
@onready var ammo_sound: AudioStreamPlayer = %AmmoSound
@onready var fail_sound: AudioStreamPlayer = %FailSound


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

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_time += delta
	weapon_holder.position.y  = start_y + sin(_time * bob_speed) * bob_height
	weapon_holder.rotate_y(spin_speed * delta)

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
		else:
			fail_sound.play()
			print("Not Enough Souls")
