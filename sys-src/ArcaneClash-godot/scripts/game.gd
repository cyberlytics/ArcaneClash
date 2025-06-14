extends Node2D

@onready var player_scene   = preload("res://scenes/player.tscn")
@onready var fireball_scene = preload("res://scenes/Fireball.tscn")
@onready var level_scene    = preload("res://scenes/level.tscn")

func _ready() -> void:
	var exe = OS.get_executable_path().to_lower()
	print("DEBUG: exe_path = ", exe)

	if Engine.is_editor_hint():
		print("→ EDITOR MODE: Starte rein als Client, kein Server‐Spawn")
		_start_as_client()
		return

	if exe.find("arcaneclashserver") != -1:
		print("→ SERVER MODE (Dedicated)")
		NetworkManager.host()
	else:
		print("→ CLIENT MODE")
		_start_as_client()

func _start_as_client() -> void:
	var lvl = level_scene.instantiate()
	add_child(lvl)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	NetworkManager.join("45.81.233.26")
	print("Client: Versuche, mich mit 45.81.233.26:4242 zu verbinden …")
	multiplayer.connected_to_server.connect(_on_connected_to_server)

func _on_connected_to_server() -> void:
	var my_id = multiplayer.get_unique_id()
	print("Client: Erfolgreich verbunden! spawn_player(", my_id, ")")
	spawn_player(my_id)

func _on_peer_connected(id: int) -> void:
	if id == multiplayer.get_unique_id():
		return

	if id == 1:
		print("Peer verbunden: ID=1 (Server), überspringe spawn_player(1) auf Client‐Seite")
		return

	print("Peer verbunden: ID=", id, " → spawn_player(", id, ")")
	spawn_player(id)

func _on_peer_disconnected(id: int) -> void:
	var p = get_node_or_null("Player_%d" % id)
	if p:
		print("Peer ID=", id, " hat getrennt → entferne Player_%d" % id)
		PlayerNameManager.remove_player_name(id)
		p.queue_free()

func spawn_player(id: int) -> void:
	if get_node_or_null("Player_%d" % id):
		return

	var p = player_scene.instantiate()
	p.name = "Player_%d" % id
	add_child(p)

	p.set_multiplayer_authority(id)
	
	# Standard-Namen zuweisen
	PlayerNameManager.assign_default_name(id)
	
	# Namen und Health im Player aktualisieren
	p.update_name_display()
	p.update_health_display()  # NEU
	
	print("→ Player_%d instanziiert und Authority gesetzt auf Peer %d" % [id, id])

@rpc("any_peer")
func remote_player_die(id: int) -> void:
	var p = get_node_or_null("Player_%d" % id)
	if p:
		print("RPC: remote_player_die(", id, ") → rufe die_and_respawn() auf")
		p.die_and_respawn()

@rpc("any_peer")
func remote_player_damage(id: int) -> void:
	var p = get_node_or_null("Player_%d" % id)
	if p:
		print("RPC: remote_player_damage(", id, ") → rufe take_damage() auf")
		p.take_damage()
