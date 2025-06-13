extends Control
#Im Spiel selbst gibt es eine Node die für Datenübertragung zuständig ist
#Die Node heißt HTTPRequest wenn man diese Sucht
@onready var http_request = $LoginRequest
@onready var username = $VBoxContainer/Username
@onready var password = $VBoxContainer/Password

func _ready():
	return
func _on_button_pressed():
	#echte ip noch umändern
	var url = "http://localhost:8000/login"
	var headers = ["Content-Type: application/json"]
	var body = {"username": username.text, "password": password.text, "bool" : false}
	var json_body = JSON.stringify(body)
	var err = http_request.request(url, headers, HTTPClient.METHOD_POST, json_body)
	if err != OK:
		print("HTTP Error2", err)
	elif err == OK:
		Global.username = username.text
		#ändern zum nächsten screen
		get_tree().change_scene_to_file("res://secenes/game.tscn")


func _on_guest_pressed():
	Global.username = str(RandomNumberGenerator)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
