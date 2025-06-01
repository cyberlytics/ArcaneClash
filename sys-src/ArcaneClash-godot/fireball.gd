extends Area2D

@export var speed: float = 650.0
var direction := Vector2.RIGHT
var owner_id: int = -1

func _ready():
	# sicherstellen, dass wir Kollisionen detektieren
	monitoring = true
	connect("body_entered", _on_body_entered)

func _physics_process(delta):
	position += direction * speed * delta
	# Optional: außerhalb des Bildschirms entfernen
	if position.x < -1000 or position.x > 5000 or position.y < -1000 or position.y > 2000:
		queue_free()

# Wird vom Schützen aufgerufen:
func setup(dir: Vector2, shooter_id: int):
	direction = dir.normalized()
	owner_id = shooter_id

func _on_body_entered(body):
	# Wenn wir auf einen Player treffen
	if body is CharacterBody2D and body.name.begins_with("Player_"):
		var hit_id = int(body.name.split("_")[1])
		# Nur andere treffen, nicht sich selbst
		if hit_id != owner_id:
			# zum Server pushen, damit der Tod verarbeitet wird
			rpc_id(1, "remote_player_die", hit_id)
			queue_free()
