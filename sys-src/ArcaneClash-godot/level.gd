extends Node2D

@onready var player_scene   = preload("res://Player.tscn")
@onready var fireball_scene = preload("res://Fireball.tscn")

func _ready():
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	var exe = OS.get_executable_path().to_lower()
	if exe.find("arcaneclashserver") != -1:
		print("SERVER MODE")
		NetworkManager.host()
	else:
		print("CLIENT MODE")
		NetworkManager.join("45.81.233.26")
		multiplayer.connected_to_server.connect(_on_connected_to_server)

func _on_connected_to_server():
	spawn_player(multiplayer.get_unique_id())

func _on_peer_connected(id: int):
	if id == multiplayer.get_unique_id():
		return
	spawn_player(id)

func _on_peer_disconnected(id: int):
	var p = get_node_or_null("Player_%d" % id)
	if p:
		p.queue_free()

func spawn_player(id: int):
	if get_node_or_null("Player_%d" % id):
		return
	var p = player_scene.instantiate()
	p.name = "Player_%d" % id
	add_child(p)
	p.set_multiplayer_authority(id)

@rpc("any_peer")
func remote_player_die(id: int):
	var p = get_node_or_null("Player_%d" % id)
	if p:
		p.die_and_respawn()
