extends Node

# Spielernamen und Heaklth
var player_names = {}
var player_health = {}
const MAX_HEALTH = 3

func set_player_name(id: int, name: String):
	player_names[id] = name
	if not player_health.has(id):
		player_health[id] = MAX_HEALTH
	print("PlayerNameManager: Spieler", id, "heißt jetzt '", name, "'")

func get_player_name(id: int) -> String:
	return player_names.get(id, "Player_" + str(id))

func has_player(id: int) -> bool:
	return player_names.has(id)

func assign_default_name(id: int):
	if not player_names.has(id):
		var default_name = "Player_" + str(id)
		player_names[id] = default_name
		player_health[id] = MAX_HEALTH
		print("PlayerNameManager: Assigned default name", default_name, "to Player", id)

func remove_player_name(id: int):
	print("PlayerNameManager: Spieler", id, "Name entfernt")
	if player_names.has(id):
		player_names.erase(id)
	if player_health.has(id):
		player_health.erase(id)

# Health Management
func get_player_health(id: int) -> int:
	return player_health.get(id, MAX_HEALTH)

func damage_player(id: int) -> int:
	if player_health.has(id):
		player_health[id] = max(0, player_health[id] - 1)
		print("PlayerNameManager: Player", id, "took damage. Health:", player_health[id])
		return player_health[id]
	return 0

func reset_player_health(id: int):
	player_health[id] = MAX_HEALTH
	print("PlayerNameManager: Reset health for Player", id)

# DEBUG
func print_all_players():
	print("=== PlayerNameManager Debug ===")
	for id in player_names.keys():
		print("Player", id, ":", player_names[id], "| Health:", get_player_health(id))
	print("===============================")
