@tool
extends Interactable
class_name AmmoVending

@export var markup: float = 1.5
@export var uses_per_wave: int = 2

@onready var ammo_sound: AudioStreamPlayer = %AmmoSound
@onready var fail_sound: AudioStreamPlayer = %FailSound


var player: Player
var uses_left: int

func _ready() -> void:
	uses_left = uses_per_wave
	
	if Engine.is_editor_hint(): return
	
	player = get_tree().get_first_node_in_group("player")
	
	var wave_manager = get_tree().get_first_node_in_group("wave_manager")
	if wave_manager == null:
		push_error("AmmoVending: no WaveManager found in group 'wave_manager'")
		return

	wave_manager.wave_cleared.connect(_on_wave_cleared)


func _on_wave_cleared(_wave_number: int):
	uses_left = uses_per_wave


func _needs_ammo(hand: Hand) -> bool:
	return hand.weapon != null \
		and hand.weapon.kind == WeaponData.Kind.GUN \
		and not hand.is_full()

func _price() -> int:
	var total := 0.0
	for hand in [player.hand_left, player.hand_right]:
		if _needs_ammo(hand):
			total += hand.weapon.refill_cost * markup
	return int(round(total / 25.0)) * 25


func get_prompt() -> String:
	if not player: return ""
	
	if uses_left <= 0:
		return "Sold Out - restocks after this wave"
	elif _price() <= 0:
		return "Ammo Full"
	
	return "[%s] Ammo Refill: %d Souls" % [UIKit.key_text("interact"), _price()]

func interact(_player: Player) -> void:
	_buy()


func _buy():
	var price := _price()
	# If there are no more uses OR no hand needs ammo OR not enough souls, return 
	if uses_left <= 0 or price <= 0 or not player.spend_souls(price):
		fail_sound.play()
		return

	for hand in [player.hand_left, player.hand_right]:
		if _needs_ammo(hand):
			hand.refill()
	uses_left -= 1
	ammo_sound.play()
