extends Area2D

@export var speed: float = 650.0
var direction := Vector2.RIGHT
var owner_id: int = -1

func _ready():
	monitoring = true
	connect("body_entered", _on_body_entered)

func _physics_process(delta):
	position += direction * speed * delta
	if position.x < -1000 or position.x > 5000 or position.y < -1000 or position.y > 2000:
		queue_free()

# Shooter
func setup(dir: Vector2, shooter_id: int):
	direction = dir.normalized()
	owner_id = shooter_id

func _on_body_entered(body):
	# Player hit
	if body is CharacterBody2D and body.name.begins_with("Player_"):
		var hit_id = int(body.name.split("_")[1])
		if hit_id != owner_id:
			# Statt sofortiger Tod: Damage verursachen
			body.take_damage()
			rpc("remote_player_damage", hit_id)
			queue_free()

@rpc("any_peer")
func remote_player_damage(id: int) -> void:
	var p = get_node_or_null("../Player_%d" % id)
	if p:
		print("RPC: remote_player_damage(", id, ") → rufe take_damage() auf")
		p.take_damage()
