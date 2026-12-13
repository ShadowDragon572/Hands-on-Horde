## A slow, visible orb fired by enemies. Flies straight, hurts the player,
## and disappears when it hits anything solid. Passes through other enemies.
class_name EnemyProjectile
extends Area3D

@export var speed : float = 14.0
@export var damage : int = 10
## Seconds before it removes itself if it never hits anything.
@export var lifetime : float = 4.0

var direction : Vector3 = Vector3.FORWARD


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


## The shooter calls this right after adding the orb to the scene.
func launch(from: Vector3, dir: Vector3) -> void:
	global_position = from
	direction = dir.normalized()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("enemies"):
		return  # Fly over the horde instead of popping on the first head.
	if body.is_in_group("player"):
		body.take_damage(damage)
	queue_free()
