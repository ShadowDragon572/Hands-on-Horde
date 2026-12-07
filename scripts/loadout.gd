extends Node
class_name Loadout

signal changed(two_handed: bool)

@export var starting_left: WeaponData
@export var starting_right: WeaponData
@export var fists: WeaponData

var _left : Hand
var _right : Hand

func setup(left_hand, right_hand):
	_left = left_hand
	_right = right_hand
	
	equip(_left.side, starting_left)
	equip(_right.side, starting_right)

func _make_copy(base: WeaponData) -> WeaponData:
	if base == null:
		base = fists
	var copy := base.duplicate() as WeaponData
	copy.source = base
	return copy
	
func equip(side: Hand.Slot, base: WeaponData):
	var copy := _make_copy(base)
	
	if copy.two_handed: # Weapon we are equipping is two handed
		_right.equip(copy)
		_left.equip(null)
		_left.support(_right)
	else: # Weapon is one handed
		if is_two_handed():
			_left.support(null)
			_right.equip(_make_copy(null))
			_left.equip(_make_copy(null))
		
		if side == Hand.Slot.LEFT:
			_left.equip(copy)
		else:
			_right.equip(copy)
	changed.emit(is_two_handed())

# Function checks if the player already owns the gun in one of their hands
func held_in(side: Hand.Slot, base: WeaponData) -> Hand:
	var hand: Hand
	if base.two_handed == true: # Two handed weapons always exist in the right hand
		hand = _right
	else:
		if side == Hand.Slot.LEFT:
			hand = _left
		else:
			hand = _right
	
	if hand.weapon == null: return null # Hand is empty
	if hand.weapon.source == base: return hand # Hand owns the same weapon as being checked
	return null # Hand owns a different weapon
	
func is_two_handed() -> bool:
	# Two Handed weapons only get equipped to the right hand
	# Check right hand first, to not error on checking two_handed on a null weapon
	return _right.weapon != null and _right.weapon.two_handed
