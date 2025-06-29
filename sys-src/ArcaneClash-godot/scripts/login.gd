extends Control

@onready var http_request = $LoginRequest
@onready var username = $VBoxContainer/Username
@onready var password = $VBoxContainer/Password

var loading_label: Label
var progress_timer: Timer

# Parallel Threading
var resources_to_load = [
	"res://scenes/player.tscn",
	"res://scenes/Fireball.tscn", 
	"res://scenes/level.tscn",
	"res://scenes/game.tscn"
]

var loaded_resources = {}
var loading_status = {}  
var is_loading = false
var loading_complete = false

func _ready():
	# wenn Server, überspring Login
	var exe = OS.get_executable_path().to_lower()
	print("DEBUG: login.gd exe_path = ", exe)
	
	if exe.find("arcaneclashserver") != -1:
		print("→ DEDICATED SERVER erkannt in Login-Scene, wechsle direkt zu Game-Scene")
		_change_to_game_scene_server()
		return
	
	# HTTP Requests - Configure exactly like browser
	if http_request:
		http_request.request_completed.connect(_on_request_completed)
		http_request.timeout = 30.0
		# Important: Set accept all SSL certificates (like browsers do for self-signed)
		http_request.accept_gzip = true
	
	# parallel threading
	_preload_game_assets_parallel()

func _preload_game_assets_parallel():
	print("Starte paralleles Laden der Spiel-Assets...")
	is_loading = true
	loading_complete = false
	
	# Lade
	_show_loading_bottom_left("Lade Spiel-Assets... 0%")
	
	for resource_path in resources_to_load:
		loading_status[resource_path] = {
			"loaded": false,
			"progress": 0.0,
			"exists": ResourceLoader.exists(resource_path)
		}
	
	for resource_path in resources_to_load:
		if ResourceLoader.exists(resource_path):
			print("Starte paralleles Loading für: ", resource_path)
			ResourceLoader.load_threaded_request(resource_path, "", true)  # use_sub_threads = true
		else:
			print("WARNUNG: Datei existiert nicht: ", resource_path)
			loading_status[resource_path]["loaded"] = true
			loading_status[resource_path]["progress"] = 1.0
	
	_monitor_parallel_loading()

func _monitor_parallel_loading():
	progress_timer = Timer.new()
	progress_timer.wait_time = 0.05 
	progress_timer.timeout.connect(_check_parallel_progress)
	progress_timer.one_shot = false
	add_child(progress_timer)
	progress_timer.start()

func _check_parallel_progress():
	if loading_complete:
		return
	
	var total_progress = 0.0
	var completed_count = 0
	var failed_count = 0
	
	for resource_path in resources_to_load:
		var status_info = loading_status[resource_path]
		
		if not status_info["exists"]:
			completed_count += 1
			failed_count += 1
			total_progress += 1.0
			continue
		
		if status_info["loaded"]:
			completed_count += 1
			total_progress += 1.0
			continue
		
		var progress_array = []
		var status = ResourceLoader.load_threaded_get_status(resource_path, progress_array)
		
		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				status_info["loaded"] = true
				status_info["progress"] = 1.0
				completed_count += 1
				total_progress += 1.0
				
				if not loaded_resources.has(resource_path):
					loaded_resources[resource_path] = ResourceLoader.load_threaded_get(resource_path)
					print("✓ Parallel geladen: ", resource_path)
			
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if progress_array.size() > 0:
					status_info["progress"] = progress_array[0]
					total_progress += progress_array[0]
				else:
					total_progress += 0.1 
			
			ResourceLoader.THREAD_LOAD_FAILED:
				print("✗ Parallel-Loading fehlgeschlagen: ", resource_path)
				status_info["loaded"] = true
				status_info["progress"] = 1.0
				completed_count += 1
				failed_count += 1
				total_progress += 1.0
			
			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				print("✗ Ungültige Ressource: ", resource_path)
				status_info["loaded"] = true
				status_info["progress"] = 1.0
				completed_count += 1
				failed_count += 1
				total_progress += 1.0
	
	var overall_progress = (total_progress / resources_to_load.size()) * 100
	
	if loading_label and is_instance_valid(loading_label):
		loading_label.text = "Lade Spiel-Assets... " + str(int(overall_progress)) + "%"
	
	if completed_count >= resources_to_load.size() and not loading_complete:
		loading_complete = true
		_on_parallel_loading_complete(failed_count)

func _on_parallel_loading_complete(failed_count: int):
	print("Paralleles Asset-Laden abgeschlossen!")
	print("Erfolgreich geladen: ", loaded_resources.size())
	print("Fehlgeschlagen: ", failed_count)
	 	
	if progress_timer and is_instance_valid(progress_timer):
		progress_timer.stop()
		progress_timer.queue_free()
		progress_timer = null
	
	is_loading = false
	
	if failed_count == 0:
		if loading_label and is_instance_valid(loading_label):
			loading_label.text = "Assets geladen! Bereit zum Spielen."
	else:
		if loading_label and is_instance_valid(loading_label):
			loading_label.text = "Assets geladen (" + str(failed_count) + " Fehler)."
	
	await get_tree().create_timer(1.5).timeout
	_hide_loading()

func _show_loading_bottom_left(text: String):
	if loading_label and is_instance_valid(loading_label):
		loading_label.queue_free()
	
	loading_label = Label.new()
	loading_label.text = text
	
	# Position unten links (20px vom Rand)
	loading_label.position = Vector2(20, get_viewport().size.y - 40)
	
	# Style the label to make it more visible
	loading_label.add_theme_font_size_override("font_size", 16)
	loading_label.add_theme_color_override("font_color", Color.WHITE)
	loading_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	loading_label.add_theme_constant_override("shadow_offset_x", 2)
	loading_label.add_theme_constant_override("shadow_offset_y", 2)
	
	add_child(loading_label)

func _change_to_game_scene_server():
	"""Spezielle Funktion für Server - ohne Gast-Name Generierung"""
	print("Server: Wechsle direkt zur Game-Scene...")
	
	await get_tree().create_timer(0.1).timeout
	
	var tree = get_tree()
	if not tree:
		print("FEHLER: Kann Szenenbaum nicht abrufen!")
		return
	
	tree.call_deferred("change_scene_to_file", "res://scenes/game.tscn")

func _show_loading(text: String):
	_show_loading_bottom_left(text)

func _hide_loading():
	if loading_label and is_instance_valid(loading_label):
		loading_label.queue_free()
		loading_label = null

func _on_button_pressed():
	if is_loading:
		_show_loading_bottom_left("Bitte warten, Assets werden noch geladen...")
		return
	
	# Basic validation
	if username.text.strip_edges().is_empty() or password.text.is_empty():
		_show_error_message("Benutzername oder Passwort darf nicht leer sein!")
		return
	
	_show_loading_bottom_left("Logge ein...")
	call_deferred("_perform_login_request")

func _perform_login_request():
	var url = "http://45.81.233.26:8000/login"
	
	# Match browser headers exactly from your network tab
	var headers = [
		"Content-Type: application/json",
		"Accept: application/json, text/plain, */*",
		"Accept-Language: en-US,en;q=0.9",
		"Cache-Control: no-cache",
		"Pragma: no-cache",
		"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"
	]
	
	# Simple body matching your working request
	var body = {
		"username": username.text,
		"password": password.text,
		"remember_me": true
	}
	var json_body = JSON.stringify(body)
	
	print("Sending login request:")
	print("URL: ", url)
	print("Body: ", json_body)
	
	var err = http_request.request(url, headers, HTTPClient.METHOD_POST, json_body)
	
	if err != OK:
		print("HTTP Error: ", err)
		_hide_loading()
		_show_error_message("Verbindungsfehler aufgetreten!")

func _on_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray):
	_hide_loading()
	
	print("=== LOGIN RESPONSE ===")
	print("Result: ", result)
	print("Response Code: ", response_code)
	print("Headers: ", headers)
	print("Body: ", body.get_string_from_utf8())
	print("=====================")
	
	if result != HTTPRequest.RESULT_SUCCESS:
		print("Request failed with result: ", result)
		_show_error_message("Server nicht erreichbar!")
		return
	
	if response_code == 200:
		# Parse response to get tokens
		var json = JSON.new()
		var parse_result = json.parse(body.get_string_from_utf8())
		
		if parse_result != OK:
			print("Failed to parse JSON response")
			_show_error_message("Ungültige Server-Antwort!")
			return
		
		var response_data = json.data
		print("Parsed response data: ", response_data)
		
		print("Login erfolgreich!")
		
		# Set Global variables
		Global.username = username.text
		Global.is_guest = false
		
		# Store login token if available
		if response_data.has("access_token"):
			Global.logintoken = response_data["access_token"]
			print("Access token stored: ", Global.logintoken.substr(0, 20) + "...")
		
		_change_to_game_scene()
	else:
		# Handle error response
		var response_text = body.get_string_from_utf8()
		print("Login failed with response: ", response_text)
		
		var error_message = "Login fehlgeschlagen!"
		
		# Try to parse error message
		var json = JSON.new()
		var parse_result = json.parse(response_text)
		if parse_result == OK and json.data is Dictionary and json.data.has("detail"):
			error_message = json.data["detail"]
		
		_show_error_message(error_message)

func _on_guest_pressed():
	if is_loading:
		_show_loading_bottom_left("Bitte warten, Assets werden noch geladen...")
		return
	
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	Global.username = "Guest_" + str(rng.randi_range(1000, 9999))
	Global.is_guest = true
	Global.logintoken = ""
	
	print("Gast-Name generiert: ", Global.username)
	_change_to_game_scene()

func _change_to_game_scene():
	if progress_timer and is_instance_valid(progress_timer):
		progress_timer.stop()
		progress_timer.queue_free()
		progress_timer = null
	
	# Fehler Handling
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
	error_label.position = Vector2(20, get_viewport().size.y - 80)
	error_label.modulate = Color.RED
	
	error_label.add_theme_font_size_override("font_size", 16)
	error_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	error_label.add_theme_constant_override("shadow_offset_x", 2)
	error_label.add_theme_constant_override("shadow_offset_y", 2)
	
	add_child(error_label)
	
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(error_label):
		error_label.queue_free()

func _exit_tree():
	if progress_timer and is_instance_valid(progress_timer):
		progress_timer.stop()
		progress_timer.queue_free()
		progress_timer = null
