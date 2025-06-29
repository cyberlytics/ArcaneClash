extends Node

var kills: int = 0
var deaths: int = 0

func _ready():
	reset_stats()

func reset_stats():
	kills = 0
	deaths = 0

func add_kill():
	kills += 1
	_send_stats_to_database()

func add_death():
	deaths += 1
	_send_stats_to_database()

func _send_stats_to_database():
	# Nur senden wenn der Spieler eingeloggt ist
	if Global.is_guest:
		return
	
	if Global.logintoken.is_empty():
		return
	
	# Berechne einfache Spielzeit (5 Minuten als Standarddauer)
	var playtime_minutes = 5.0
	
	var stats_data = {
		"username": Global.username,
		"kills": kills,
		"deaths": deaths,
		"playtime_mins": playtime_minutes,
		"match_result": "win" 
	}
	
	print("Sende Statistiken:", stats_data)
	_send_stats_request(stats_data)

func _send_stats_request(stats_data: Dictionary):
	"""Sendet die HTTP-Anfrage für Statistik-Update"""
	var http_request = HTTPRequest.new()
	add_child(http_request)
	http_request.request_completed.connect(_on_stats_request_completed)
	
	var url = "http://45.81.233.26:8000/update_stats"
	var headers = [
		"Content-Type: application/json",
		"Authorization: Bearer " + Global.logintoken
	]
	
	var json_body = JSON.stringify(stats_data)
	print("Stats-Request Body:", json_body)
	
	var err = http_request.request(url, headers, HTTPClient.METHOD_POST, json_body)
	if err != OK:
		print("Fehler beim Senden der Statistiken:", err)
		http_request.queue_free()

func _on_stats_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray):
	"""Behandelt die Antwort der Statistik-Anfrage"""
	print("=== STATS UPDATE RESPONSE ===")
	print("Result:", result)
	print("Response Code:", response_code)
	print("Response Body:", body.get_string_from_utf8())
	print("=============================")
	
	if response_code == 200:
		print("Statistikenaktualisiert!")
	else:
		print("Fehler Statistiken")
	
	var http_request = get_children().filter(func(child): return child is HTTPRequest)
	if http_request.size() > 0:
		http_request[0].queue_free()

func player_killed_enemy():
	add_kill()

func player_died():
	add_death()

func get_current_stats() -> Dictionary:
	return {
		"kills": kills,
		"deaths": deaths,
		"kd_ratio": float(kills) / max(deaths, 1)
	}
