# game.gd
extends Node2D

# ——— Preloads für Player, Fireball und Level ———
@onready var player_scene   = preload("res://scenes/player.tscn")
@onready var fireball_scene = preload("res://scenes/Fireball.tscn")
@onready var level_scene    = preload("res://scenes/level.tscn")

func _ready() -> void:
	# Debug: Zeige den aktuellen Executable‐Pfad
	var exe = OS.get_executable_path().to_lower()
	print("DEBUG: exe_path = ", exe)

	# 0) Im Editor ▶ (Engine.is_editor_hint) wollen wir nicht in den Dedicated‐Server‐Zweig,
	#    sondern rein in den normalen Client‐Flow (damit beim ▶-Klicken nur 1 Charakter entsteht).
	if Engine.is_editor_hint():
		print("→ EDITOR MODE: Starte rein als Client, kein Server‐Spawn")
		_start_as_client()
		return

	# 1) Wenn der Dateiname irgendwo "arcaneclashserver" enthält, dann sind wir ein Dedicated‐Server
	if exe.find("arcaneclashserver") != -1:
		print("→ SERVER MODE (Dedicated)")
		NetworkManager.host()
		# HIER **kein** spawn_player() aufrufen – der Server bleibt nahezu „unsichtbar“ (kein Player).
	else:
		# 2) Ansonsten sind wir ein Client‐Export (Windows‐ oder Linux‐Client)
		print("→ CLIENT MODE")
		_start_as_client()


# ——— Kapselt den „Client‐Flow“ (Level laden + Verbinden + Player‐Spawn) ———
func _start_as_client() -> void:
	# 1) Lade das Level (nur TileMap + Camera2D, aber NOCH KEIN Player)
	var lvl = level_scene.instantiate()
	add_child(lvl)

	# 2) Verbinde wichtige Netzwerk‐Signale
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	# 3) Versuche, dich zum echten Dedicated‐Server zu verbinden
	NetworkManager.join("45.81.233.26")
	print("Client: Versuche, mich mit 45.81.233.26:4242 zu verbinden …")
	multiplayer.connected_to_server.connect(_on_connected_to_server)


# ——— CLIENT: Wird aufgerufen, sobald der Connect zum Server fertig ist ———
func _on_connected_to_server() -> void:
	var my_id = multiplayer.get_unique_id()
	print("Client: Erfolgreich verbunden! spawn_player(", my_id, ")")
	spawn_player(my_id)


# ——— Wenn ein neuer Peer (Server oder anderer Client) verbunden ist ———
func _on_peer_connected(id: int) -> void:
	# 1) Ignoriere, falls es der eigene Client ist (wurde ja schon in _on_connected_to_server gespawnt).
	if id == multiplayer.get_unique_id():
		return

	# 2) **IGNORIERE** den Server‐Peer (ID 1), damit auf Client‐Seite kein „Server‐Char“ entsteht.
	if id == 1:
		print("Peer verbunden: ID=1 (Server), überspringe spawn_player(1) auf Client‐Seite")
		return

	# 3) Für alle anderen Peers (also echte Mitspieler) spawn_player aufrufen
	print("Peer verbunden: ID=", id, " → spawn_player(", id, ")")
	spawn_player(id)


# ——— Wenn ein Peer die Verbindung trennt ———
func _on_peer_disconnected(id: int) -> void:
	var p = get_node_or_null("Player_%d" % id)
	if p:
		print("Peer ID=", id, " hat getrennt → entferne Player_%d" % id)
		p.queue_free()


# ——— Erzeugt einen <Player_ID>‐Node und setzt beim Creator die Autorität ———
func spawn_player(id: int) -> void:
	if get_node_or_null("Player_%d" % id):
		# Existiert bereits, nichts tun
		return

	var p = player_scene.instantiate()
	p.name = "Player_%d" % id
	add_child(p)

	# Setzt Multiplayer‐Master (Autorität) auf jene peer-ID:
	p.set_multiplayer_authority(id)
	print("→ Player_%d instanziiert und Authority gesetzt auf Peer %d" % [id, id])


# ——— RPC: Feuerball meldet hier den Tod eines Spielers → respawnen ———
@rpc("any_peer")
func remote_player_die(id: int) -> void:
	var p = get_node_or_null("Player_%d" % id)
	if p:
		print("RPC: remote_player_die(", id, ") → rufe die_and_respawn() auf")
		p.die_and_respawn()
