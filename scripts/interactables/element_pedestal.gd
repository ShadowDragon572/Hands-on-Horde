@tool
## Sells one element. F infuses the left hand, E the right, paid in souls.
## Floats a glowing orb in the element's colour, with the same bob, beam and light
## swell as a weapon buy.
class_name ElementPedestal
extends Interactable

@export var element : ElementData: set = _set_element
@export var left_icon : Texture2D
@export var right_icon : Texture2D
@export var icon_size : int = 28

@export_group("Floating Animation")
@export var bob_height : float = 0.15
@export var bob_speed : float = 2.0
@export var spin_speed : float = 1.0
## How tall the floating icon is, in metres.
@export var icon_height : float = 0.6
## On: the icon always faces you. Off: it spins with the holder, like a weapon on a weapon buy.
@export var icon_billboard : bool = false

@export_group("Attention")
@export var beam_range : float = 25.0
@export var beam_height : float = 25.0
@export var light_swell : float = 2.0
@export var swell_time : float = 1.0

@onready var symbol_holder : Marker3D = %SymbolHolder
@onready var buy_sound : AudioStreamPlayer = %BuySound
@onready var fail_sound : AudioStreamPlayer = %FailSound
@onready var omni_light : OmniLight3D = $OmniLight3D

## Shared by every pedestal (static), so the tip shows once per session.
static var infuse_tip_shown := false

var _player : Player
var _symbol : Node3D
var beam : MeshInstance3D
var beam_on := false
var beam_tween : Tween
var _time : float
var start_y : float


func _set_element(value: ElementData) -> void:
	element = value
	if is_node_ready():
		_show_symbol()


func _ready() -> void:
	_show_symbol()
	start_y = symbol_holder.position.y
	if Engine.is_editor_hint() or element == null:
		return
	_build_beam()
	_start_light_swell()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or element == null:
		return
	_time += delta
	symbol_holder.position.y = start_y + sin(_time * bob_speed) * bob_height
	symbol_holder.rotate_y(spin_speed * delta)
	_update_beam()


## A glowing orb with the element's name above it. Swap the orb for element.icon later.
func _show_symbol() -> void:
	if _symbol:
		_symbol.queue_free()
		_symbol = null
	if element == null:
		return
	omni_light.light_color = element.color

	_symbol = Node3D.new()
	if element.icon:
		_symbol.add_child(_make_icon())
	else:
		_symbol.add_child(_make_orb())

	var label := Label3D.new()
	label.text = element.display_name.to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.outline_size = 12
	label.pixel_size = 0.01
	label.modulate = element.color
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD  # Drawn as solid, so the beam can't cut it.
	label.position.y = icon_height / 2.0 + 0.55
	_symbol.add_child(label)

	symbol_holder.add_child(_symbol)

## The element's icon as a flat, glowing card.
func _make_icon() -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = element.icon
	# pixel_size is metres per pixel, so this makes any icon exactly icon_height tall.
	sprite.pixel_size = icon_height / element.icon.get_height()
	sprite.shaded = false        # Glows, ignores lighting, like the orb did.
	sprite.double_sided = true   # Still visible from behind while it spins.
	# Drawn as solid, like the label, so the transparent beam can't cut through it.
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if icon_billboard:
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return sprite


## The glowing orb, for an element that doesn't have an icon yet.
func _make_orb() -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = element.color
	mesh.material = mat
	var orb := MeshInstance3D.new()
	orb.mesh = mesh
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return orb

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
	mat.albedo_color = Color(element.color, 0.15)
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

# Buying

func _hand(player: Player, side: Hand.Slot) -> Hand:
	return player.hand_right if side == Hand.Slot.RIGHT else player.hand_left


## What pressing this hand's key would do: "Infuse 1500", or "Infused" if it already has this element.
func _hand_status(player: Player, side: Hand.Slot) -> String:
	if _hand(player, side).element == element:
		return "[color=#9a9a9a]Infused[/color]"
	return "Infuse %d" % element.infuse_cost


func get_prompt() -> String:
	if element == null:
		return ""
	var title := "[color=#%s]%s[/color]  ·  %s" % [element.color.to_html(false),
			element.display_name, element.status_name]
	if element.icon:
		title = "%s %s" % [UIKit.icon_tag(element.icon, icon_size), title]
	var player : Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return title
	# Left first, so the prompt matches where your hands are on screen.
	var left := "%s %s %s" % [UIKit.icon_tag(left_icon, icon_size),
			UIKit.key_tag("interact_alt"), _hand_status(player, Hand.Slot.LEFT)]
	var right := "%s %s %s" % [UIKit.key_tag("interact"),
			_hand_status(player, Hand.Slot.RIGHT), UIKit.icon_tag(right_icon, icon_size)]
	return "%s\n%s        %s" % [title, left, right]


func interact(player: Player) -> void:
	_infuse(player, Hand.Slot.RIGHT)


func interact_alt(player: Player) -> void:
	_infuse(player, Hand.Slot.LEFT)


func _infuse(player: Player, side: Hand.Slot) -> void:
	if element == null:
		return
	var hand := _hand(player, side)
	if hand.element == element or not player.spend_souls(element.infuse_cost):
		fail_sound.play()
		return
	hand.infuse(element, 1)
	if element.infuse_sound:
		buy_sound.stream = element.infuse_sound
		buy_sound.volume_db = element.infuse_volume_db
	buy_sound.play()
	_show_infuse_tip()


func _show_infuse_tip() -> void:
	if infuse_tip_shown:
		return
	infuse_tip_shown = true
	get_tree().call_group("hint", "show_hint",
			"Every hit from an infused hand, gun or fists, carries its element. " +
			"Each hand holds one; two-handed guns use your right hand's.")
