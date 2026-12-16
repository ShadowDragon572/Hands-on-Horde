## Every number for the six element reactions, in one Inspector file:
## res://elements/reactions.tres. Reactions and StatusEffects read it from there.
class_name ReactionSettings
extends Resource

## After an enemy reacts, it can't react again for this long. Hits still apply statuses.
@export var reaction_cooldown : float = 1.0
## Pop the reaction's name up over the enemy.
@export var show_names : bool = true

@export_group("Conduct (Water + Electro)")
@export var conduct_color : Color = Color(0.55, 0.8, 1.0)
@export var conduct_damage : int = 20
## Soaked enemies within this distance of the target get hit too.
@export var conduct_radius : float = 7.0
@export var conduct_stun : float = 0.6
@export var conduct_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var conduct_volume_db : float = 0.0

@export_group("Overload (Fire + Electro)")
@export var overload_color : Color = Color(1.0, 0.6, 0.2)
@export var overload_damage : int = 30
@export var overload_radius : float = 3.5
## The explosion effect. Put scenes/enemies/explosion.tscn here.
@export var explosion_scene : PackedScene
@export var overload_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var overload_volume_db : float = 0.0

@export_group("Firestorm (Fire + Air)")
@export var firestorm_color : Color = Color(1.0, 0.45, 0.2)
@export var firestorm_damage : int = 10
@export var firestorm_radius : float = 5.0
@export var firestorm_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var firestorm_volume_db : float = 0.0

@export_group("Steam (Fire + Water)")
@export var steam_color : Color = Color(1.0, 1.0, 1.0, 0.15)
@export var steam_radius : float = 4.0
@export var steam_lifetime : float = 3.0
## Speed inside the cloud. Enemies in it also can't start an attack.
@export_range(0.05, 1.0) var steam_slow : float = 0.5
@export var steam_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var steam_volume_db : float = 0.0

@export_group("Chill (Water + Air)")
@export var chill_color : Color = Color(0.75, 0.95, 1.0)
@export var chill_radius : float = 3.0
@export var chill_time : float = 2.5
@export_range(0.05, 1.0) var chill_slow : float = 0.15
@export var chill_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var chill_volume_db : float = 0.0

@export_group("Storm (Air + Electro)")
@export var storm_color : Color = Color(0.85, 0.8, 1.0)
## Enemies within this distance get pulled in.
@export var storm_pull_radius : float = 7.0
## Pull speed per metre of distance, so far enemies get yanked harder.
@export var storm_pull_strength : float = 2.5
@export var storm_lift : float = 3.0
## Seconds between the pull and the lightning strike.
@export var storm_delay : float = 0.45
@export var storm_strike_radius : float = 3.0
@export var storm_damage : int = 25
@export var storm_stun : float = 0.5
@export var storm_pull_sound : AudioStream
@export var storm_strike_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var storm_pull_volume_db : float = 0.0
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var storm_strike_volume_db : float = 0.0
