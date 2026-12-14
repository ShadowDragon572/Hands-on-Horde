extends Area3D
class_name AmbienceZone
## A looping background sound for one area of the map.
##
## Setup: add an Area3D, attach this script, give it a CollisionShape3D (a BoxShape3D
## sized to cover the area), and drop a sound file into "Stream" in the Inspector.
## It makes its own AudioStreamPlayer, so you don't need to add one.
##
## When the player is inside several zones at once (e.g. a big "Main" zone that
## covers the whole map, plus a smaller "Fire" zone), only the zone with the
## HIGHEST priority plays. The others fade out. Leaving a zone fades back.

@export var stream : AudioStream
## Higher wins when zones overlap. Use 0 for the whole-map base zone, 10 for areas.
@export var zone_priority : int = 10
## Loudness when this zone is active. -6 dB is a good start when ambience is your music.
@export_range(-40.0, 6.0, 0.5) var volume_db : float = -6.0
## Seconds to fade in/out when you cross the border.
@export var fade_time : float = 1.5
## Bus to play on. Falls back to "Music", then "Master", if the bus doesn't exist.
@export var bus : StringName = &"Ambience"

const SILENT_DB := -60.0

# Shared by every AmbienceZone: the zones the player is standing in right now.
static var _zones_with_player : Array[AmbienceZone] = []

var _player : AudioStreamPlayer
var _tween : Tween


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_mask = 1  # the player is on physics layer 1

	_player = AudioStreamPlayer.new()
	_player.stream = _make_looping(stream)
	_player.bus = _pick_bus()
	_player.volume_db = SILENT_DB
	# Keep humming while the game is paused (upgrade menu, pause menu).
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# If the player spawns already inside this zone, body_entered still fires
	# on the first physics frame, so nothing else is needed here.


func _exit_tree() -> void:
	_zones_with_player.erase(self)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if not _zones_with_player.has(self):
		_zones_with_player.append(self)
	_refresh_all()


func _on_body_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_zones_with_player.erase(self)
	_refresh_all()


## Work out which zone wins, then tell every zone to fade up or down.
static func _refresh_all() -> void:
	var winner : AmbienceZone = null
	for zone in _zones_with_player:
		if is_instance_valid(zone) and (winner == null or zone.zone_priority > winner.zone_priority):
			winner = zone
	for node in Engine.get_main_loop().get_nodes_in_group("ambience_zone"):
		(node as AmbienceZone)._fade(node == winner)


func _enter_tree() -> void:
	add_to_group("ambience_zone")


func _fade(on: bool) -> void:
	if _player == null or _player.stream == null:
		return
	if on and not _player.playing:
		_player.play()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_player, "volume_db", volume_db if on else SILENT_DB, fade_time)
	if not on:
		_tween.tween_callback(_player.stop)


func _pick_bus() -> StringName:
	for b in [bus, &"Music", &"Master"]:
		if AudioServer.get_bus_index(b) != -1:
			return b
	return &"Master"


## Turn looping on in code so you don't have to tick it in the Import dock.
func _make_looping(s: AudioStream) -> AudioStream:
	if s == null:
		return null
	s = s.duplicate()
	if s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.loop = true
	elif s is AudioStreamWAV:
		var wav := s as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = wav.get_length() * wav.mix_rate if wav.mix_rate > 0 else 0
	return s
