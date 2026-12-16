## One corner of the HUD: shows what a hand is holding, its ammo, its reload,
## and which keys use it right now.
## Fonts, sizes and the panel style come from res://assets/theme/main_theme.tres.
extends PanelContainer

const TIER_NUMERALS := ["", "I", "II", "III"]
## Ammo text turns this color when the magazine is nearly empty.
const LOW_AMMO_COLOR := Color(1, 0.35, 0.3)
## The ammo line for melee weapons ("Melee") is drawn this faint.
const MELEE_TEXT_COLOR := Color(1, 1, 1, 0.55)

@export var side : Hand.Slot = Hand.Slot.RIGHT

var _reload_tween : Tween
var _weapon : WeaponData  # What this hand holds, so the key hint knows if it can reload.
var _two_handed : bool = false
var _empty := false

@onready var icon : TextureRect = %Icon
@onready var name_label : Label = %NameLabel
@onready var element_row: HBoxContainer = $MarginContainer/HBoxContainer/VBoxContainer/ElementRow
@onready var element_icon: TextureRect = %ElementIcon
@onready var element_label: Label = %ElementLabel
@onready var ammo_label : Label = %AmmoLabel
@onready var reload_bar : ProgressBar = %ReloadBar
@onready var keys_label : Label = %KeysLabel


func _ready() -> void:
	# The right panel mirrors the left one: text hugs the right edge, icon on the outside.
	if side == Hand.Slot.RIGHT:
		for label in [name_label, element_label, ammo_label, keys_label]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		element_row.alignment = BoxContainer.ALIGNMENT_END
		element_row.move_child(element_icon, -1)
		icon.get_parent().move_child(icon, -1)
		icon.flip_h = true

func bind(hand: Hand, loadout: Loadout) -> void:
	hand.weapon_changed.connect(_on_weapon_changed)
	hand.ammo_changed.connect(_on_ammo_changed)
	hand.reload_started.connect(_on_reload_started)
	hand.reload_finished.connect(_on_reload_finished)
	hand.element_changed.connect(_on_element_changed)
	loadout.changed.connect(_on_loadout_changed)

	_show_reload_bar(false)
	# The hand may already be holding something by the time we connect.
	_on_weapon_changed(hand.weapon)
	if hand.weapon:
		hand.emit_ammo()
	_on_element_changed(hand.element, hand.element_tier)
	_on_loadout_changed(loadout.is_two_handed())


func _on_weapon_changed(weapon: WeaponData) -> void:
	_empty = false
	_on_reload_finished()
	_weapon = weapon
	_update_keys()
	icon.texture = weapon.icon if weapon else null
	# No icon means no empty 64 px gap: the text moves over to the edge.
	icon.visible = icon.texture != null
	name_label.text = UIKit.weapon_name(weapon)
	# The ammo line always keeps its space, so both corner panels stay the same height.
	# Guns fill it in _on_ammo_changed(), which the hand sends right after this.
	if weapon and weapon.kind == WeaponData.Kind.MELEE:
		ammo_label.text = "Melee"
		ammo_label.modulate = MELEE_TEXT_COLOR
	elif weapon == null:
		ammo_label.text = " "


func _on_ammo_changed(current: int, max_ammo: int, reserve: int) -> void:
	if max_ammo < 0:
		return
		
	# When all ammo runs out show special text
	if current == 0 and reserve == 0:
		ammo_label.text = "EMPTY"
	else:
		ammo_label.text = "%d / %d" % [current, reserve]
	# Turn red when the magazine is nearly empty.
	ammo_label.modulate = LOW_AMMO_COLOR if current * 4 <= max_ammo else Color.WHITE
	
	_empty = current == 0 and reserve == 0
	_update_keys()

func _on_reload_started(duration: float) -> void:
	_show_reload_bar(true)
	reload_bar.value = 0.0
	if _reload_tween:
		_reload_tween.kill()
	_reload_tween = create_tween()
	_reload_tween.tween_property(reload_bar, "value", reload_bar.max_value, duration)


func _on_reload_finished() -> void:
	if _reload_tween:
		_reload_tween.kill()
	_show_reload_bar(false)


## Fades the bar instead of hiding it, so it keeps its space
## and the panel doesn't change height every reload.
func _show_reload_bar(on: bool) -> void:
	reload_bar.modulate.a = 1.0 if on else 0.0


func _on_loadout_changed(two_handed: bool) -> void:
	_two_handed = two_handed
	if side == Hand.Slot.LEFT:
		# The two-handed weapon is shown on the right panel only.
		visible = not _two_handed
	_update_keys()


## "FIRE I" in the element's colour, or nothing for a hand with no element.
func _on_element_changed(element: ElementData, tier: int) -> void:
	element_row.visible = element != null
	if element == null:
		return
	element_label.text = "%s %s" % [element.display_name.to_upper(), TIER_NUMERALS[clampi(tier, 0, 3)]]
	element_label.modulate = element.color
	element_icon.texture = element.icon
	element_icon.visible = element.icon != null

## "LMB  ·  reload Q". Melee weapons (and empty hands) can't reload, so they only show the attack key.
func _update_keys() -> void:
	var fire : String
	var reload : String
	if side == Hand.Slot.LEFT:
		fire = UIKit.key_text("fire_left")
		reload = UIKit.key_text("reload_left")
	elif _two_handed:
		# A two-handed weapon answers to both buttons and both reload keys.
		fire = "%s / %s" % [UIKit.key_text("fire_left"), UIKit.key_text("fire_right")]
		reload = "%s / %s" % [UIKit.key_text("reload_left"), UIKit.key_text("reload_right")]
	else:
		fire = UIKit.key_text("fire_right")
		reload = UIKit.key_text("reload_right")

	if _empty:
		keys_label.text = "Press %s to drop" % UIKit.key_text("drop_weapon")
		return

	if _weapon and _weapon.kind == WeaponData.Kind.GUN:
		keys_label.text = "%s  ·  reload %s" % [fire, reload]
	else:
		keys_label.text = fire
