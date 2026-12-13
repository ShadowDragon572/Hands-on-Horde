extends Control

var _player : Player

@onready var interact_label: RichTextLabel = %InteractLabel
@onready var panel: PanelContainer = $PanelContainer

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player:
		_player.interact_target_changed.connect(_on_interact_target_changed)
	hide()

func _on_interact_target_changed(target : Interactable) -> void:
	if target != null:
		interact_label.text = "[center]%s[/center]" % target.get_prompt()
		panel.reset_size()                 # shrink to fit the new text
		panel.position = -panel.size / 2.0 # re-center on the popup's anchor
		show()
	else:
		hide()
