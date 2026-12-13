## Shared "damage everything in a radius" code for the drone, mortar strikes and mines.
## Static functions don't need an instance: call them as Blast.detonate(...).
class_name Blast


## Hurts the player and/or enemies within `radius` of `center`, then spawns `effect` there.
## Pass 0 for player_damage or enemy_damage to leave that side unharmed.
## `ignore` is skipped (usually whoever exploded, so it doesn't damage itself).

## Tree has to be passed in since static functions don't belong to any node so you can't do get_tree()
static func detonate(tree: SceneTree, center: Vector3, radius: float,
		player_damage: int, enemy_damage: int, effect: PackedScene,
		rewarded: bool = false, ignore: Node = null) -> void:
			
	var player := tree.get_first_node_in_group("player") as Node3D
	if player_damage > 0 and player and center.distance_to(player.global_position) <= radius:
		player.take_damage(player_damage)

	if enemy_damage > 0:
		for enemy in tree.get_nodes_in_group("enemies"):
			if enemy != ignore and center.distance_to(enemy.global_position) <= radius:
				enemy.take_damage(enemy_damage, rewarded)

	if effect:
		var fx := effect.instantiate()
		tree.current_scene.add_child(fx)
		fx.global_position = center
