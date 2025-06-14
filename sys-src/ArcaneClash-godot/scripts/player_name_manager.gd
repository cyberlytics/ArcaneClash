extends Node

# Dictionary das Player IDs zu Namen mapped
var player_names: Dictionary = {}
var player_health: Dictionary = {}  # NEU: Health tracking
var next_player_number: int = 1

const MAX_HEALTH: int = 3  # 3 Leben

func get_player_name(player_id: int) -> String:
	if player_names.has(player_id):
		return player_names[player_id]
	else:
		# Fallback: "Spieler X" wenn kein Name gesetzt
		return "Spieler %d" % player_id

func set_player_name(player_id: int, name: String) -> void:
	player_names[player_id] = name
	print("PlayerNameManager: Spieler %d heißt jetzt '%s'" % [player_id, name])

# Für die aktuelle Implementation: automatisch "Spieler 1", "Spieler 2" etc.
func assign_default_name(player_id: int) -> void:
	var default_name = "Spieler %d" % next_player_number
	set_player_name(player_id, default_name)
	next_player_number += 1
	
	# Health initialisieren
	player_health[player_id] = MAX_HEALTH
	print("PlayerNameManager: Spieler %d startet mit %d Leben" % [player_id, MAX_HEALTH])

# Health-System
func get_player_health(player_id: int) -> int:
	return player_health.get(player_id, MAX_HEALTH)

func damage_player(player_id: int) -> int:
	if not player_health.has(player_id):
		player_health[player_id] = MAX_HEALTH
	
	player_health[player_id] -= 1
	var remaining_health = player_health[player_id]
	
	print("PlayerNameManager: Spieler %d getroffen! Verbleibende Leben: %d" % [player_id, remaining_health])
	
	if remaining_health <= 0:
		# Tod - Health zurücksetzen
		player_health[player_id] = MAX_HEALTH
		print("PlayerNameManager: Spieler %d ist gestorben! Leben zurückgesetzt." % player_id)
	
	return remaining_health

func reset_player_health(player_id: int) -> void:
	player_health[player_id] = MAX_HEALTH
	print("PlayerNameManager: Spieler %d Health zurückgesetzt auf %d" % [player_id, MAX_HEALTH])

# Später für Database-Integration
func load_player_name_from_database(player_id: int, username: String) -> void:
	# TODO: Hier später Database-Abfrage
	set_player_name(player_id, username)
	
# Namen entfernen wenn Spieler disconnected
func remove_player_name(player_id: int) -> void:
	if player_names.has(player_id):
		player_names.erase(player_id)
		print("PlayerNameManager: Spieler %d Name entfernt" % player_id)
	
	if player_health.has(player_id):
		player_health.erase(player_id)
		print("PlayerNameManager: Spieler %d Health entfernt" % player_id)
