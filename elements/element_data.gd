## One element (Fire, Water, Air, Electro): how it looks, what it costs,
## and the numbers for the status it puts on enemies.
## Make one .tres per element in res://elements/. Same idea as WeaponData.
class_name ElementData
extends Resource

enum Kind { FIRE, WATER, AIR, ELECTRO }

@export var kind : Kind = Kind.FIRE
@export var display_name : String = "Fire"
## The status it puts on enemies. Shown on the pedestal.
@export var status_name : String = "Burning"
@export var color : Color = Color(1.0, 0.55, 0.35)
## Optional. Not used yet; the pedestal shows a glowing orb until there's an icon.
@export var icon : Texture2D

@export_group("Shop")
## What Tier I costs at the pedestal.
@export var infuse_cost : int = 1500
## Optional. Plays when a hand is infused. Falls back to the pedestal's buy sound.
@export var infuse_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var infuse_volume_db : float = 0.0

@export_group("Status")
## Seconds the status lasts. Every new hit starts it over.
@export var duration : float = 3.0
## Plays when this status first lands on an enemy. Not on refreshes, so an SMG
## doesn't play it on every bullet.
@export var status_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var status_volume_db : float = 0.0

# Only your element's group matters. The rest are ignored.
@export_group("Fire: Burning")
@export var burn_damage : int = 3
## Seconds between burn ticks.
@export var burn_interval : float = 0.5
## Optional. Plays on each burn tick. Keep it quiet: it repeats every burn_interval.
@export var burn_tick_sound : AudioStream
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var burn_tick_volume_db : float = -8.0

@export_group("Water: Soaked")
## Enemy speed is multiplied by this. 0.6 means 40% slower.
@export_range(0.1, 1.0) var slow_multiplier : float = 0.6
## A direct Water hit also soaks every enemy within this distance. 0 turns the splash off.
@export var splash_radius : float = 2.5
## Seconds before the same enemy can splash again, so automatic guns don't spam it.
@export var splash_cooldown : float = 0.3

@export_group("Electro: Shocked")
## Seconds the enemy is frozen.
@export var stun_time : float = 0.5
## After a stun ends, it can't be stunned again for this long, so an SMG can't stun-lock.
@export var stun_cooldown : float = 2.0

@export_group("Air: Windswept")
## Push away from you, in m/s.
@export var knockback_force : float = 7.0
## Push upward, in m/s. Getting them off the ground is what makes the push last.
@export var knockback_lift : float = 3.5
## Seconds before the same enemy can be pushed again, so automatic guns don't juggle.
@export var knockback_cooldown : float = 0.5
## Gravity is multiplied by this while Windswept, so they float down slower.
@export_range(0.1, 1.0) var lighten_gravity : float = 0.6
