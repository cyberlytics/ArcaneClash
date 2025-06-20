extends Control

@onready var http_request = $LoginRequest
@onready var username = $VBoxContainer/Username
@onready var password = $VBoxContainer/Password

var loading_label: Label

func _ready():
	# wenn Server, überspring Login
	var exe = OS.get_executable_path().to_lower()
	print("DEBUG: login.gd exe_path = ", exe)
	
	if exe.find("arcaneclashserver") != -1:
		print("→ DEDICATED SERVER erkannt in Login-Scene, wechsle direkt zu Game-Scene")
		_change_to_game_scene_server()
		return
	
	# HTTP Requests
	if http_request:
		http_request.request_completed.connect(_on_request_completed)
	
	# preloading
	_preload_game_assets()

func _preload_game_assets():
	print("Lade Spiel-Assets vor...")
	
	var _player_scene = preload("res://scenes/player.tscn")
	var _fireball_scene = preload("res://scenes/Fireball.tscn")
	var _level_scene = preload("res://scenes/level.tscn")
	var _game_scene = preload("res://scenes/game.tscn")
	
	print("Spiel-Assets erfolgreich vorgeladen!")

func _change_to_game_scene_server():
	"""Spezielle Funktion für Server - ohne Gast-Name Generierung"""
	print("Server: Wechsle direkt zur Game-Scene...")
	
	# kleiner delay
	await get_tree().create_timer(0.1).timeout
	
	var tree = get_tree()
	if not tree:
		print("FEHLER: Kann Szenenbaum nicht abrufen!")
		return
	
	tree.call_deferred("change_scene_to_file", "res://scenes/game.tscn")

func _show_loading(text: String):
	if loading_label and is_instance_valid(loading_label):
		loading_label.queue_free()
	
	loading_label = Label.new()
	loading_label.text = text
	loading_label.position = Vector2(50, 50)
	add_child(loading_label)

func _hide_loading():
	if loading_label and is_instance_valid(loading_label):
		loading_label.queue_free()
		loading_label = null

func _on_button_pressed():
	_show_loading("Logge ein...")
	
	# HTTP Request für Login
	var url = "http://localhost:8000/login"
	var headers = ["Content-Type: application/json"]
	var body = {"username": username.text, "password": password.text, "bool": false}
	var json_body = JSON.stringify(body)
	
	var err = http_request.request(url, headers, HTTPClient.METHOD_POST, json_body)
	
	if err != OK:
		print("HTTP Error: ", err)
		_hide_loading()
		_show_error_message("Verbindungsfehler aufgetreten!")

func _on_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray):
	_hide_loading()
	
	print("HTTP Response Code: ", response_code)
	print("Response Body: ", body.get_string_from_utf8())
	
	if response_code == 200:
		print("Login erfolgreich!")
		Global.username = username.text
		Global.is_guest = false
		_change_to_game_scene()
	else:
		print("Login fehlgeschlagen. Response Code: ", response_code)
		_show_error_message("Login fehlgeschlagen! Bitte überprüfe deine Eingaben.")

func _on_guest_pressed():
	# Gast Name
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	Global.username = "Guest_" + str(rng.randi_range(1000, 9999))
	Global.is_guest = true
	
	print("Gast-Name generiert: ", Global.username)
	_change_to_game_scene()

func _change_to_game_scene():
	if not is_inside_tree():
		print("FEHLER: Node ist nicht mehr im Szenenbaum!")
		return
	
	var tree = get_tree()
	if not tree:
		print("FEHLER: Kann Szenenbaum nicht abrufen!")
		return
	
	if not ResourceLoader.exists("res://scenes/game.tscn"):
		print("FEHLER: game.tscn nicht gefunden!")
		_show_error_message("Spiel-Szene konnte nicht gefunden werden!")
		return
	
	print("Lade game.tscn...")
	
	await get_tree().create_timer(0.1).timeout
	
	tree.call_deferred("change_scene_to_file", "res://scenes/game.tscn")

func _show_error_message(message: String):
	var error_label = Label.new()
	error_label.text = message
	error_label.position = Vector2(50, 100)
	error_label.modulate = Color.RED
	add_child(error_label)
	
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(error_label):
		error_label.queue_free()
