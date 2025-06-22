extends Area2D

@export var speed: float = 3200.0
@export var max_lifetime: float = 5.0
var direction := Vector2.RIGHT
var owner_id: int = -1
var lifetime: float = 0.0
var has_hit_player: bool = false  # Verhindert mehrfache Hits

func _ready():
	monitoring = true
	connect("body_entered", _on_body_entered)
	connect("area_entered", _on_area_entered)

func _physics_process(delta):
	# Lifetime tracking
	lifetime += delta
	if lifetime >= max_lifetime:
		queue_free()
		return
	
	# Movement
	position += direction * speed * delta
	
	# Erweiterte Grenzen
	if position.x < -10000 or position.x > 15000 or position.y < -5000 or position.y > 10000:
		queue_free()

func setup(dir: Vector2, shooter_id: int):
	direction = dir.normalized()
	owner_id = shooter_id

func _on_body_entered(body):
	# Verhindere mehrfache Hits
	if has_hit_player:
		return
	
	# Kollision mit Spielern
	if body is CharacterBody2D and body.name.begins_with("Player_"):
		var hit_id = int(body.name.split("_")[1])
		if hit_id != owner_id:
			has_hit_player = true  # Markiere als getroffen
			
			# NUR der Server verarbeitet Schaden
			if multiplayer.is_server():
				print("SERVER: Fireball trifft Player", hit_id)
				var game_node = get_tree().get_current_scene()
				if game_node.has_method("remote_player_damage"):
					game_node.remote_player_damage(hit_id)
			
			queue_free()
			return
	
	# Kollision mit Wänden
	if body is StaticBody2D or body is TileMap or body.is_in_group("walls"):
		print("Fireball trifft Wand/Map-Element")
		_hit_wall()

func _on_area_entered(area):
	if area.is_in_group("walls") or area.is_in_group("obstacles"):
		print("Fireball trifft Area-Hindernis")
		_hit_wall()

func _hit_wall():
	print("Fireball explodiert an der Wand!")
	queue_free()

# Diese RPC-Funktion entfernen - wird nicht mehr gebraucht
# @rpc("any_peer")
# func remote_player_damage(id: int) -> void:
#	 ...
