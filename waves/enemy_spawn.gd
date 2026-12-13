## One line of a wave: an enemy scene and how many of it to spawn.
class_name EnemySpawn
extends Resource

@export var enemy_scene : PackedScene
@export var count : int = 5
## Only spawn this enemy where the walk to the player is at least this long.
## 0 uses the wave manager's normal min_spawn_distance. Good for mortars: 40 or more.
@export var min_path_distance : float = 0.0
