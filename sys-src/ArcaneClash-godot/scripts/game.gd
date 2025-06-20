extends Node2D

@onready var player_scene   = preload("res://scenes/player.tscn")
@onready var fireball_scene = preload("res://scenes/Fireball.tscn")
@onready var level_scene    = preload("res://scenes/level.tscn")

var spawn_positions = {
	1: Vector2(0, 0),      
	2: Vector2(7000, 0)    
}
var next_spawn_index = 1

func _ready() -> void:
	var exe = OS.get_executable_path().to_lower()
	print("DEBUG: exe_path = ", exe)

	if Engine.is_editor_hint():
		print("→ EDITOR MODE: Starte rein als Client, kein Server‐Spawn")
		_start_as_client()
		return

	if exe.find("arcaneclashserver") != -1:
		print("→ SERVER MODE (Dedicated)")
		_start_as_server()
	else:
		print("→ CLIENT MODE")
		_start_as_client()

func _start_as_server() -> void:
	# Load level for server
	var lvl = level_scene.instantiate()
	add_child(lvl)
	
	# Setup server
	NetworkManager.host()
	
	# Connection Events
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	
	print("Server: Ready and waiting for connections...")

func _start_as_client() -> void:
	var lvl = level_scene.instantiate()
	add_child(lvl)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)

	NetworkManager.join("45.81.233.26")
	print("Client: Versuche, mich mit 45.81.233.26:4242 zu verbinden …")

func _on_connected_to_server() -> void:
	var my_id = multiplayer.get_unique_id()
	print("Client: Erfolgreich verbunden! ID=", my_id)
	
	var username = Global.username if Global.username != "" else "Player_" + str(my_id)
	print("Sende Username zum Server: ", username)
	rpc_id(1, "register_player_username", my_id, username)
	
	# kurzer delay dann request spawn
	await get_tree().create_timer(0.2).timeout
	print("Request spawn für Player ID:", my_id)
	rpc_id(1, "request_player_spawn", my_id)

func _on_connection_failed() -> void:
	print("Client: Verbindung zum Server fehlgeschlagen!")

func _on_peer_connected(id: int) -> void:
	print("Peer verbunden: ID=", id)
	
	# Server handelt spawning
	if multiplayer.is_server():
		if id != 1:  # Der Server hat keinen Spieler
			print("Server: Peer", id, "verbunden, warte auf Username...")

func _on_peer_disconnected(id: int) -> void:
	var p = get_node_or_null("Player_%d" % id)
	if p:
		print("Peer ID=", id, " hat getrennt → entferne Player_%d" % id)
		PlayerNameManager.remove_player_name(id)
		p.queue_free()

@rpc("any_peer")
func register_player_username(id: int, username: String) -> void:
	if multiplayer.is_server():
		print("Server: Registriere Username für Player", id, ":", username)
		PlayerNameManager.set_player_name(id, username)

@rpc("any_peer")
func request_player_spawn(id: int) -> void:
	if multiplayer.is_server():
		print("Server: Spawn request für Player", id)
		spawn_player(id)

func spawn_player(id: int) -> void:
	if get_node_or_null("Player_%d" % id):
		print("Player_%d already exists, skipping spawn" % id)
		return

	var p = player_scene.instantiate()
	p.name = "Player_%d" % id
	
	var spawn_pos = get_spawn_position(next_spawn_index)
	p.global_position = spawn_pos
	next_spawn_index += 1
	
	add_child(p)
	p.set_multiplayer_authority(id)
	
	# Standard-Namen zuweisen
	if not PlayerNameManager.has_player(id):
		PlayerNameManager.assign_default_name(id)
	
	# Namen und Health im Player aktualisieren
	p.update_name_display()
	p.update_health_display()
	
	print("→ Player_%d instanziiert bei Position %s und Authority gesetzt auf Peer %d" % [id, spawn_pos, id])
	
	rpc("sync_player_spawn", id, spawn_pos, PlayerNameManager.get_player_name(id))

func get_spawn_position(spawn_index: int) -> Vector2:
	if spawn_positions.has(spawn_index):
		return spawn_positions[spawn_index]
	else:
		# For additional players, space them out
		return Vector2(spawn_index * 1000, 0)

@rpc("any_peer")
func sync_player_spawn(id: int, spawn_pos: Vector2, player_name: String) -> void:
	if not multiplayer.is_server():
		if not get_node_or_null("Player_%d" % id):
			var p = player_scene.instantiate()
			p.name = "Player_%d" % id
			p.global_position = spawn_pos
			add_child(p)
			p.set_multiplayer_authority(id)
			
			PlayerNameManager.set_player_name(id, player_name)
			p.update_name_display()
			p.update_health_display()
			
			print("Client: Player_%d synchronized at position %s with name %s" % [id, spawn_pos, player_name])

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
