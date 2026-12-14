## A "coming soon" sign for an element station (Fire, Water, Electro, Air).
## Looking at it shows "Fire upgrades / Coming soon" in the interact popup,
## and a floating label above it says the same from far away.
## Pressing E or F only shows a short tip. Nothing can be bought yet.
##
## Setup: add a StaticBody3D as a child of each Element placeholder box,
## attach this script, and set Element Name and Label Color. That's it:
## the script makes its own collision box and label when the game starts.
extends Interactable

@export var element_name : String = "Fire"
@export var label_color : Color = Color(1.0, 0.55, 0.35)
## How high the floating label sits above the box, in meters.
@export var label_height : float = 2.2
## Size of the box the player looks at. A bit bigger than the 3 x 2.1 x 3
## placeholder, so the interact ray hits this before the box itself.
@export var box_size : Vector3 = Vector3(3.3, 2.4, 3.3)


func _ready() -> void:
	# Layer 2 is "interact", the layer the player's InteractRay looks for.
	collision_layer = 2
	collision_mask = 0
	_make_collision()
	_make_label()


func _make_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = box_size
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)


func _make_label() -> void:
	var label := Label3D.new()
	label.text = "%s\nComing Soon" % element_name.to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED  # Always faces the camera.
	label.font_size = 64
	label.outline_size = 16
	label.pixel_size = 0.01
	label.modulate = label_color
	label.position.y = label_height
	add_child(label)


func get_prompt() -> String:
	return "%s Upgrades\n[color=#9a9a9a]Coming Soon[/color]" % element_name


func interact(_player : Player) -> void:
	get_tree().call_group("hint", "show_hint", "Elemental upgrades are coming in a future update.")


func interact_alt(_player : Player) -> void:
	interact(_player)
