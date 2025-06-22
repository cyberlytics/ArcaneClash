extends Node

# Best of Three System
var player_wins = {1: 0, 2: 0}  
var max_wins = 2  
var game_over = false
var winner_id = -1
var ui_layer: CanvasLayer = null
var score_boxes: Array[Control] = []
var victory_screen: Control = null
var restart_votes = {1: false, 2: false}
var restart_ready = false

signal player_scored(player_id: int)
signal game_won(winner_id: int)
signal restart_voted(player_id: int, voted: bool)

func _ready():
	print("GameManager: Initialized Best of Three system")

func reset_game():
	player_wins = {1: 0, 2: 0}
	game_over = false
	winner_id = -1
	restart_votes = {1: false, 2: false}
	restart_ready = false
	
	print("GameManager: Game reset")
	
	if victory_screen and is_instance_valid(victory_screen):
		victory_screen.visible = false
	
	_clear_score_display()

func add_win(player_id: int):
	"""Fügt einem Spieler einen Sieg hinzu"""
	if game_over:
		return
	
	if not player_wins.has(player_id):
		player_wins[player_id] = 0
	
	player_wins[player_id] += 1
	print("GameManager: Player", player_id, "scored! Wins:", player_wins[player_id])
	
	player_scored.emit(player_id)
	_add_score_box(player_id)
	
	if player_wins[player_id] >= max_wins:
		_trigger_victory(player_id)

func _trigger_victory(winning_player_id: int):
	"""Behandelt den Spielsieg"""
	game_over = true
	winner_id = winning_player_id
	
	print("GameManager: Player", winning_player_id, "wins the game!")
	game_won.emit(winning_player_id)
	
	_hide_all_players()
	
	_show_victory_screen(winning_player_id)

func _hide_all_players():
	var game_scene = get_tree().get_current_scene()
	for child in game_scene.get_children():
		if child.name.begins_with("Player_"):
			child.visible = false
			child.set_physics_process(false)
			print("GameManager: Verstecke", child.name)

func _add_score_box(player_id: int):
	if not ui_layer or not is_instance_valid(ui_layer):
		return
	
	var score_container = ui_layer.get_node_or_null("ScoreContainer")
	if not score_container:
		score_container = Control.new()
		score_container.name = "ScoreContainer"
		score_container.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		score_container.size.y = 100
		ui_layer.add_child(score_container)
	
	var total_boxes = player_wins[1] + player_wins[2]
	var box_width = 60
	var box_spacing = 20
	var start_x = (get_viewport().size.x / 2) - ((total_boxes * (box_width + box_spacing)) / 2)
	var x_pos = start_x + (score_boxes.size() * (box_width + box_spacing))
	
	var box = _create_score_box(Vector2(x_pos, 20), player_id)
	score_container.add_child(box)
	score_boxes.append(box)
	
	print("GameManager: Score-Box hinzugefügt für Player", player_id, "Position:", box.position)

func _create_score_box(pos: Vector2, player_id: int) -> Control:
	"""Erstellt eine Score-Box"""
	var box = Control.new()
	box.name = "ScoreBox_" + str(score_boxes.size())
	box.position = pos
	box.size = Vector2(60, 60)
	
	var color_rect = ColorRect.new()
	if player_id == 1:
		color_rect.color = Color.BLUE
	else:
		color_rect.color = Color.RED
	color_rect.size = Vector2(60, 60)
	box.add_child(color_rect)
	
	return box

func _clear_score_display():
	"""Entfernt alle Score-Boxen"""
	if not ui_layer or not is_instance_valid(ui_layer):
		return
	
	var score_container = ui_layer.get_node_or_null("ScoreContainer")
	if score_container:
		score_container.queue_free()
	
	score_boxes.clear()
	print("GameManager: Score-Display gecleart")

func _show_victory_screen(winning_player_id: int):
	"""Zeigt den Gewinner-Bildschirm"""
	if not ui_layer:
		return
	
	if not victory_screen or not is_instance_valid(victory_screen):
		_create_victory_screen()
	var winner_name = PlayerNameManager.get_player_name(winning_player_id)
	var winner_color = Color.BLUE if winning_player_id == 1 else Color.RED
	if winner_name == "" or winner_name.begins_with("Player_"):
		winner_name = "Spieler " + str(winning_player_id)
	
	print("GameManager: Victory Screen - Winner ID:", winning_player_id, "Name:", winner_name)
	
	var victory_label = victory_screen.get_node("VictoryLabel")
	victory_label.text = winner_name + " hat gewonnen!"
	victory_label.add_theme_color_override("font_color", winner_color)
	
	_update_restart_button()
	
	victory_screen.visible = true

func _create_victory_screen():
	"""Erstellt den Victory Screen"""
	if not ui_layer:
		return
	
	victory_screen = Control.new()
	victory_screen.name = "VictoryScreen"
	victory_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	victory_screen.visible = false
	
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 0.8)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	victory_screen.add_child(bg)
	
	var victory_label = Label.new()
	victory_label.name = "VictoryLabel"
	victory_label.text = "Spieler hat gewonnen!"
	victory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	victory_label.add_theme_font_size_override("font_size", 72)
	victory_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	victory_label.add_theme_constant_override("shadow_offset_x", 4)
	victory_label.add_theme_constant_override("shadow_offset_y", 4)
	victory_label.position = Vector2(0, get_viewport().size.y * 0.3)
	victory_label.size = Vector2(get_viewport().size.x, 100)
	victory_screen.add_child(victory_label)
	
	var restart_button = Button.new()
	restart_button.name = "RestartButton"
	restart_button.text = "Nochmal spielen"
	restart_button.custom_minimum_size = Vector2(300, 80)
	restart_button.position = Vector2((get_viewport().size.x - 300) / 2, get_viewport().size.y * 0.6)
	restart_button.pressed.connect(_on_restart_button_pressed)
	victory_screen.add_child(restart_button)
	
	var info_label = Label.new()
	info_label.name = "InfoLabel"
	info_label.text = "Warte auf andere Spieler..."
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.add_theme_font_size_override("font_size", 24)
	info_label.add_theme_color_override("font_color", Color.GRAY)
	info_label.position = Vector2(0, get_viewport().size.y * 0.75)
	info_label.size = Vector2(get_viewport().size.x, 50)
	info_label.visible = false
	victory_screen.add_child(info_label)
	
	ui_layer.add_child(victory_screen)

func _on_restart_button_pressed():
	"""Behandelt Restart-Button Klicks"""
	var my_player_id = _get_my_player_id()
	if my_player_id == -1:
		print("GameManager: Konnte eigene Player ID nicht finden")
		return
	
	restart_votes[my_player_id] = true
	restart_voted.emit(my_player_id, true)
	
	print("GameManager: Player", my_player_id, "voted for restart")
	_update_restart_button()
	
	if restart_votes[1] and restart_votes[2]:
		_start_new_round()

func _get_my_player_id() -> int:
	var my_multiplayer_id = multiplayer.get_unique_id()
	var game_scene = get_tree().get_current_scene()
	
	for child in game_scene.get_children():
		if child.name.begins_with("Player_"):
			var player_id = int(child.name.split("_")[1])
			if child.get_multiplayer_authority() == my_multiplayer_id:
				return player_id
	
	return -1

func _update_restart_button():
	if not victory_screen or not is_instance_valid(victory_screen):
		return
	
	var restart_button = victory_screen.get_node_or_null("RestartButton")
	var info_label = victory_screen.get_node_or_null("InfoLabel")
	var my_player_id = _get_my_player_id()
	
	if restart_button and my_player_id != -1:
		if restart_votes[my_player_id]:
			restart_button.disabled = true
			restart_button.text = "✓ Bereit!"
			restart_button.modulate = Color.GREEN
			
			if info_label:
				info_label.visible = true
		else:
			restart_button.disabled = false
			restart_button.text = "Nochmal spielen"
			restart_button.modulate = Color.WHITE
			
			if info_label:
				info_label.visible = false

func _start_new_round():
	"""Startet eine neue Runde"""
	print("GameManager: Starting new round - beide Spieler sind bereit!")
	
	reset_game()
	var game_scene = get_tree().get_current_scene()
	if game_scene.has_method("restart_round"):
		game_scene.restart_round()

func set_ui_layer(layer: CanvasLayer):
	"""Setzt den UI-Layer für die Score-Anzeige"""
	ui_layer = layer
