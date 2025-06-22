extends Node2D

@onready var player_scene   = preload("res://scenes/player.tscn")
@onready var fireball_scene = preload("res://scenes/Fireball.tscn")
@onready var level_scene    = preload("res://scenes/level.tscn")

var spawn_positions = {
	1: Vector2(0, 0),      
	2: Vector2(7000, 0)    
}
var next_spawn_index = 1
var server_ready = false

var ui_layer: CanvasLayer = null

func _ready() -> void:
	var exe = OS.get_executable_path().to_lower()
	print("DEBUG: exe_path = ", exe)

	# Wir machen UI über den Code anstatt über eine extra szene
	_setup_ui_layer()
	
	GameManager.set_ui_layer(ui_layer)
	GameManager.player_scored.connect(_on_player_scored)
	GameManager.game_won.connect(_on_game_won)

	if Engine.is_editor_hint():
		print("EDITOR MODE: Starte rein als Client, kein Server-Spawn")
		_start_as_client()
		return

	if exe.find("arcaneclashserver") != -1:
		print("SERVER MODE (Dedicated)")
		_start_as_server()
	else:
		print("CLIENT MODE")
		_start_as_client()

func _setup_ui_layer():
	"""Erstellt UI Layer für Score-Anzeige"""
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI_Layer"
	ui_layer.layer = 100  # über dem Spiel
	add_child(ui_layer)

func _start_as_server() -> void:
	var lvl = level_scene.instantiate()
	add_child(lvl)
	
	NetworkManager.host()
	
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	
	await get_tree().create_timer(0.5).timeout
	server_ready = true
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
	
	await get_tree().create_timer(0.5).timeout
	print("Request spawn für Player ID:", my_id)
	rpc_id(1, "request_player_spawn", my_id)

func _on_connection_failed() -> void:
	print("Client: Verbindung zum Server fehlgeschlagen!")

func _on_peer_connected(id: int) -> void:
	print("Peer verbunden: ID=", id)
	
	if multiplayer.is_server():
		if id != 1:
			print("Server: Peer", id, "verbunden, warte auf Username...")
			
			if server_ready:
				_sync_existing_players_to_new_client(id)
			else:
				print("Server noch nicht bereit, warte...")
				await get_tree().create_timer(0.2).timeout
				_sync_existing_players_to_new_client(id)

func _sync_existing_players_to_new_client(new_client_id: int):
	"""Sendet alle bereits existierenden Spieler an den neuen Client"""
	print("Server: Synchronisiere existierende Spieler für Client", new_client_id)
	
	for child in get_children():
		if child.name.begins_with("Player_"):
			var player_id = int(child.name.split("_")[1])
			var player_name = PlayerNameManager.get_player_name(player_id)
			var player_pos = child.global_position
			
			print("Sende Player", player_id, "an neuen Client", new_client_id)
			rpc_id(new_client_id, "sync_player_spawn", player_id, player_pos, player_name)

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
		
		if not server_ready:
			print("Server noch nicht bereit, verzögere Spawn...")
			await get_tree().create_timer(0.3).timeout
		
		var spawn_attempts = 0
		while spawn_attempts < 3:
			if _try_spawn_player(id):
				break
			spawn_attempts += 1
			print("Spawn-Versuch", spawn_attempts + 1, "für Player", id)
			await get_tree().create_timer(0.2).timeout

func _try_spawn_player(id: int) -> bool:
	if get_node_or_null("Player_%d" % id):
		print("Player_%d already exists, skipping spawn" % id)
		return true
	
	if not server_ready:
		print("Server nicht bereit für Spawn")
		return false
	
	spawn_player(id)
	return true

func spawn_player(id: int) -> void:
	var p = player_scene.instantiate()
	p.name = "Player_%d" % id
	
	var spawn_pos = get_spawn_position(next_spawn_index)
	p.global_position = spawn_pos
	next_spawn_index += 1
	
	add_child(p)
	p.set_multiplayer_authority(id)
	
	if not PlayerNameManager.has_player(id):
		PlayerNameManager.assign_default_name(id)
	
	await get_tree().process_frame
	
	p.update_name_display()
	p.update_health_display()
	
	print("Player_%d instanziiert bei Position %s und Authority gesetzt auf Peer %d" % [id, spawn_pos, id])
	
	rpc("sync_player_spawn", id, spawn_pos, PlayerNameManager.get_player_name(id))

func get_spawn_position(spawn_index: int) -> Vector2:
	if spawn_positions.has(spawn_index):
		return spawn_positions[spawn_index]
	else:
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
			
			await get_tree().process_frame
			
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

# Player Kill Handler
@rpc("any_peer")
func player_killed(victim_id: int, killer_id: int) -> void:
	"""Behandelt einen Spieler-Kill für Best-of-Three"""
	if multiplayer.is_server():
		print("Server: Player", killer_id, "killed Player", victim_id)
		GameManager.add_win(killer_id)
		
		# Sync alle Clients
		rpc("sync_player_kill", victim_id, killer_id)

@rpc("any_peer")
func sync_player_kill(victim_id: int, killer_id: int) -> void:
	"""Synchronisiert Kill für Client-seitige UI Updates"""
	if not multiplayer.is_server():
		print("Client: Player", killer_id, "killed Player", victim_id)
		
		var killer_name = PlayerNameManager.get_player_name(killer_id)
		var victim_name = PlayerNameManager.get_player_name(victim_id)
		
		print("Client: Killer Name:", killer_name, "Victim Name:", victim_name)
		
		GameManager.add_win(killer_id)

func restart_round():
	"""Startet eine neue Runde (wird von GameManager aufgerufen)"""
	print("Game: Starte neue Runde!")
	
	# Cleart das Spiel
	_clear_all_fireballs()
	_respawn_all_players()
	
	if multiplayer.is_server():
		rpc("sync_round_restart")

@rpc("any_peer")
func sync_round_restart():
	if not multiplayer.is_server():
		print("Client: Round restart received")
		_clear_all_fireballs()
		_respawn_all_players()

func _clear_all_fireballs():
	var fireballs = get_tree().get_nodes_in_group("fireballs")
	for fireball in fireballs:
		if is_instance_valid(fireball):
			fireball.queue_free()
	print("Game: Alle Fireballs entfernt")

func _respawn_all_players():
	for child in get_children():
		if child.name.begins_with("Player_"):
			var player_id = int(child.name.split("_")[1])
			
			var spawn_index = 1 if player_id == 1 else 2
			child.global_position = get_spawn_position(spawn_index)
			child.velocity = Vector2.ZERO
			
			PlayerNameManager.reset_player_health(player_id)
			child.update_health_display()
			
			child.visible = true
			child.set_physics_process(true)
			
			print("Game: Player", player_id, "respawned and made visible")

func _on_player_scored(player_id: int):
	"""Wird aufgerufen wenn ein Spieler punktet"""
	print("Game: Player", player_id, "scored!")

func _on_game_won(winner_id: int):
	"""Wird aufgerufen wenn das Spiel gewonnen wurde"""
	print("Game: Player", winner_id, "won the game!")
