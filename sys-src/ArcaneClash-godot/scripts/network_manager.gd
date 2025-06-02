extends Node

const PORT = 4242
var server_id: int = -1

func host():
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_server(PORT)
	if err != OK:
		print("Server start failed: ", err)
	else:
		multiplayer.multiplayer_peer = peer
		server_id = multiplayer.get_unique_id()
		print("Server läuft auf Port %d, ID = %d" % [PORT, server_id])

func join(ip: String):
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_client(ip, PORT)
	if err != OK:
		print("Client connect failed: ", err)	
	else:
		multiplayer.multiplayer_peer = peer
		print("Verbinde zu %s:%d" % [ip, PORT])
