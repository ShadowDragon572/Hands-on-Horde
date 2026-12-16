## Plays one-off 3D sounds that aren't tied to a node: reactions, status hits.
## Static, like Blast: call it as SoundFX.play_at(get_tree(), stream, position).
class_name SoundFX
extends RefCounted

## The same sound can't start again within this many seconds, so a crowd hit
## in one frame doesn't play the same sound ten times on top of itself.
const MIN_GAP := 0.06

## AudioStream -> when it last started, in seconds. Shared by every call (static).
static var _last_played : Dictionary = {}


static func play_at(tree: SceneTree, stream: AudioStream, pos: Vector3,
		volume_db: float = 0.0, pitch_variation: float = 0.08) -> void:
	if stream == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var last : float = _last_played.get(stream, -100.0)
	if now - last < MIN_GAP:
		return
	_last_played[stream] = now

	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"SFX"  # Through the lo-fi filter, like every other game sound.
	player.volume_db = volume_db
	# A little random pitch, so repeats don't sound robotic.
	player.pitch_scale = randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	tree.current_scene.add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()
