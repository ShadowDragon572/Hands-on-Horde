## Everything that describes one weapon: its stats, its model and how it feels.
## Make one .tres file per weapon type (Pistol, SMG, Axe...).
## The game gives the player a *copy* of these, so each owned weapon can later
## get its own upgrades and remembers its own ammo.
class_name WeaponData
extends Resource

enum Kind { GUN, MELEE }
enum MeleeStyle { SWING, JAB, SLAM }

@export var display_name : String = "Weapon"
@export var icon : Texture2D
## The scene with the weapon model in it. Needs a Marker3D named "Muzzle" for guns,
## and can have a Marker3D named "LeftGrip" where the left hand holds a two-handed weapon.
@export var viewmodel : PackedScene
@export var kind : Kind = Kind.GUN
## Takes up both hands. Always sits in the right hand, the left hand helps hold it.
@export var two_handed : bool = false

@export_group("Gun")
## Bullets per magazine.
@export var magazine_size : int = 12
## Spare bullets you can carry on top of the magazine.
@export var max_reserve : int = 48
## Seconds a reload takes.
@export var reload_time : float = 1.5
## Shots per second.
@export var fire_rate : float = 6.0
## Keep firing while the button is held.
@export var automatic : bool = false
@export var damage : int = 1
## Extra enemies a shot passes through.
@export var pierce : int = 0
## Rays per trigger pull. 1 for normal guns, 6 to 10 for a shotgun.
@export var pellets : int = 1
## How wide the cone is, in degrees from the center. 0 = perfectly accurate.
@export_range(0.0, 30.0, 0.5, "suffix:°") var spread_degrees : float = 0.0

@export_group("Damage Falloff")
## Full damage up to this distance, in meters.
@export var falloff_start : float = 0.0
## At this distance and beyond, damage is down to min_damage_ratio.
## Leave both at 0 for no falloff.
@export var falloff_end : float = 0.0
## How much damage is left at falloff_end. 0.3 = 30%.
@export_range(0.0, 1.0, 0.05) var min_damage_ratio : float = 0.3

@export_group("Melee")
## How far in front of the camera the hit reaches, in meters.
@export var melee_range : float = 2.0
## How wide the hit is, in meters.
@export var melee_radius : float = 0.7
## Seconds for one full swing.
@export var swing_time : float = 0.45
## Which placeholder tween this melee weapon uses.
@export var melee_style : MeleeStyle = MeleeStyle.SWING

@export_group("Recoil")
## How far the hand is pushed back, in meters (local X, Y, Z).
@export var recoil_kick : Vector3 = Vector3(0.0, 0.01, 0.06)
## How far the muzzle climbs, in degrees (local X, Y, Z).
@export var recoil_climb : Vector3 = Vector3(6.0, 0.0, 0.0)
## Random sideways twist and roll per shot, in degrees.
@export var recoil_random : float = 1.5
## Seconds for the hand to return to rest.
@export var recoil_recover_time : float = 0.12

@export_group("Impact")
## Camera shake when this weapon hits something (0 = none, 0.5 = explosion).
@export_range(0.0, 1.0, 0.01) var hit_shake : float = 0.15
## Seconds the game freezes on a hit. Keep it tiny.
@export_range(0.0, 0.2, 0.01, "suffix:s") var hit_stop : float = 0.05

@export_group("Reload Animation")
## How far the hand drops, in meters.
@export var reload_dip : float = 0.3
## Hand tilt at the bottom of the dip, in degrees. Mirrored automatically for the left hand.
@export var reload_tilt : Vector3 = Vector3(-25.0, 0.0, 15.0)

@export_group("Audio")
@export var fire_sound : AudioStream
@export var reload_sound : AudioStream
@export var hit_sound : AudioStream
## Makes this weapon's fire sounds louder or quieter. +6 dB is about twice as loud.
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var fire_volume_db : float = 0.0
## Makes this weapon's hit sounds louder or quieter. +6 dB is about twice as loud.
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var hit_volume_db : float = 0.0

@export_group("Shop")
@export var cost : int
@export var refill_cost : int
## Size of the model on a weapon buy pedestal (1 = same as in your hand).
@export var pedestal_scale : float = 0.5
## Extra height on a weapon buy pedestal, in meters, for models that clip into it.
@export var pedestal_height : float = 0.0

# The .tres this copy was made from.
var source : WeaponData
# Not exported: this changes while you play. -1 means "full, fill me up on first equip".
var current_ammo : int = -1
var reserve_ammo : int = -1

## Damage one pellet does at this distance (before the player's bonus).
func damage_at(distance: float) -> int:
	if falloff_end <= falloff_start:
		return damage # No falloff set up.
	var t := clampf((distance - falloff_start) / (falloff_end - falloff_start), 0.0, 1.0)
	return maxi(1, roundi(damage * lerpf(1.0, min_damage_ratio, t)))
