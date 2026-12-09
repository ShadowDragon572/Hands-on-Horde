@tool
extends Interactable

class_name WeaponBuy

@export var weapon: WeaponData: set = _set_weapon

@onready var weapon_holder: Marker3D = %WeaponHolder
@onready var buy_sound: AudioStreamPlayer = %BuySound
@onready var ammo_sound: AudioStreamPlayer = %AmmoSound
@onready var fail_sound: AudioStreamPlayer = %FailSound


var display_model: Node3D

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
	
	
func _ready() -> void:
	_show_weapon()

func _hand_text(player: Player, side: Hand.Slot, action: String) -> String:
	var hand_text : String
	var current_hand : Hand = player.loadout.held_in(side, weapon)
	if current_hand:
		if weapon.kind == WeaponData.Kind.MELEE:
			hand_text = "[%s] Owned" % UIKit.key_text(action)
		elif current_hand.is_full():
			hand_text = "[%s] Ammo - Full" % UIKit.key_text(action)
		else:
			hand_text = "[%s] Ammo - %d" % [UIKit.key_text(action), weapon.refill_cost] 
	else:
		hand_text = "[%s] Buy - %d" % [UIKit.key_text(action), weapon.cost]
	return hand_text

func get_prompt() -> String:
	if weapon == null: # Makes sure if pedastal isn't set up, doesn't crash
		return ""
		
	var player : Player = get_tree().get_first_node_in_group("player")
	if player == null:
		var display: String = "%s - %d souls" % [weapon.display_name, weapon.cost]
		if not weapon.two_handed:
			display += " [F] Left hand"
		return display
	
	var right_text : String = _hand_text(player, Hand.Slot.RIGHT, "interact")
	
	var left_text : String = ""
	if not weapon.two_handed:
		left_text = _hand_text(player, Hand.Slot.LEFT, "interact_alt")
	
	return "%s   %s   %s" % [weapon.display_name, right_text, left_text]


func interact(player : Player) -> void:
	_buy(player, Hand.Slot.RIGHT)
func interact_alt(player : Player) -> void:
	_buy(player, Hand.Slot.LEFT)
	
func _buy(player : Player, side : Hand.Slot):
	if weapon == null: return
	
	var hand : Hand = player.loadout.held_in(side, weapon)
	
	if hand:
		if hand.is_full():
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
