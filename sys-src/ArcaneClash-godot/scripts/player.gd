extends CharacterBody2D

@export var dash_speed:    float = 3500.0
@export var dash_duration: float = 0.25
@export var dash_cooldown: float = 0.5
@export var fireball_scene: PackedScene
@export var fireball_cooldown: float = 0.25
@export var death_zone_y: float = 2300.0 

const SPEED      = 2000.0
const GRAVITY    = 5000.0
const JUMP_FORCE = -3500.0

var can_dash:   bool = true
var is_dashing: bool = false
var facing:     int  = 1   
var player_id:  int  = -1
var can_shoot_fireball: bool = true

@onready var sprite: AnimatedSprite2D        = $"AnimatedSprite2D"
@onready var fireball_spawn_node: Marker2D  = $"FireballSpawnPoint"
@onready var name_label: Label              = $"NameLabel"
@onready var health_label: Label            = $"HealthLabel"  
@onready var world_root = get_tree().get_current_scene()

func _ready():
	if name.begins_with("Player_"):
		player_id = int(name.split("_")[1])
	
	print("Player._ready(): ID=", player_id, ", Authority=", get_multiplayer_authority())
	
	setup_name_label()
	setup_health_label()
	
	await get_tree().process_frame
	update_name_display()
	update_health_display()
	
	if not fireball_scene:
		fireball_scene = preload("res://scenes/Fireball.tscn")

func setup_name_label():
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	
	var font_size = 138
	name_label.add_theme_font_size_override("font_size", font_size)
	
	var player_color = _get_player_color()
	
	name_label.add_theme_color_override("font_color", player_color)
	name_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	name_label.add_theme_constant_override("shadow_offset_x", 3)
	name_label.add_theme_constant_override("shadow_offset_y", 3)
	name_label.add_theme_color_override("font_outline_color", Color.BLACK)
	name_label.add_theme_constant_override("outline_size", 3)

func setup_health_label():
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	
	var font_size = 80
	health_label.add_theme_font_size_override("font_size", font_size)
	
	health_label.add_theme_color_override("font_color", Color.RED)
	health_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	health_label.add_theme_constant_override("shadow_offset_x", 2)
	health_label.add_theme_constant_override("shadow_offset_y", 2)
	health_label.add_theme_color_override("font_outline_color", Color.BLACK)
	health_label.add_theme_constant_override("outline_size", 2)

func _get_player_color() -> Color:
	match player_id:
		1:
			return Color.BLUE    # Spieler 1 Blau
		2:
			return Color.RED     # Spieler 2 Rot
		_:
			return Color.WHITE   # Fallback

func update_name_display():
	if player_id != -1:
		var player_name = PlayerNameManager.get_player_name(player_id)
		name_label.text = player_name
		
		var player_color = _get_player_color()
		name_label.add_theme_color_override("font_color", player_color)
		
		print("Player", player_id, "name updated to:", player_name, "with color:", player_color)
		rpc("remote_update_name", player_name, player_color)

func update_health_display():
	if player_id != -1:
		var health = PlayerNameManager.get_player_health(player_id)
		var health_text = "♥".repeat(health)
		health_label.text = health_text
		rpc("remote_update_health", health_text)

func take_damage():
	if not multiplayer.is_server() and not is_multiplayer_authority():
		return
		
	if player_id != -1:
		var remaining_health = PlayerNameManager.damage_player(player_id)
		update_health_display()
		
		if multiplayer.is_server():
			rpc("remote_take_damage_sync", remaining_health)
		
		if remaining_health <= 0:
			# STATS TRACKING: Player died
			if is_multiplayer_authority():
				StatsTracker.player_died()
				print("StatsTracker: Player", player_id, "died - death recorded")
			
			_award_kill_point()
			die_and_respawn()
		else:
			show_damage_effect()

func _award_kill_point():
	"""Gibt dem anderen Spieler einen Punkt für den Kill"""
	var other_player_id = 2 if player_id == 1 else 1
	
	print("Player", player_id, "wurde getötet - Player", other_player_id, "bekommt Punkt")
	
	# STATS TRACKING: Award kill to the player who made the kill
	# Da wir nicht wissen welcher Player der Killer ist, tracken wir den Kill
	# für den Spieler der das damage verursacht hat (der mit Authority)
	if is_multiplayer_authority():
		# Dieser Player ist gestorben, also bekommt der andere einen Kill
		# Aber nur der Killer soll den Kill bekommen, nicht das Opfer
		# Daher tracken wir hier nur wenn es sich um eine direkte Konfrontation handelt
		print("Kill point awarded to Player", other_player_id)
	
	if multiplayer.is_server():
		var game_scene = get_tree().get_current_scene()
		if game_scene.has_method("player_killed"):
			game_scene.player_killed(player_id, other_player_id)

# Neue Funktion um Kills zu tracken - wird von außen aufgerufen
func award_kill_to_player():
	"""Rufe diese Funktion auf wenn dieser Spieler einen Kill bekommt"""
	if is_multiplayer_authority():
		StatsTracker.player_killed_enemy()
		print("StatsTracker: Player", player_id, "got a kill - kill recorded")

func show_damage_effect():
	sprite.modulate = Color.RED
	await get_tree().create_timer(0.2).timeout
	sprite.modulate = Color.WHITE

func _physics_process(delta):
	if not is_multiplayer_authority():
		return

	if global_position.y >= death_zone_y:
		print("Player", player_id, "ist in die Death Zone gefallen! Teleportiere zurück...")
		_handle_death_zone_fall()
		return

	var input_dir = Vector2.ZERO
	if Input.is_action_pressed("ui_right"):
		input_dir.x = 1
	elif Input.is_action_pressed("ui_left"):
		input_dir.x = -1

	if input_dir.x != 0:
		facing = input_dir.x
		sprite.flip_h = (facing < 0)  

	if is_dashing:
		move_and_slide()
		return

	if Input.is_action_just_pressed("ui_accept"):
		if is_on_floor():
			velocity.y = JUMP_FORCE
			can_dash = true
		elif can_dash:
			_start_dash(input_dir)
			return

	velocity.y += GRAVITY * delta
	velocity.x = input_dir.x * SPEED

	move_and_slide()
	rpc("remote_update_position",
		global_position,
		velocity,
		sprite.flip_h
	)

func _handle_death_zone_fall():
	"""Behandelt das Fallen in die Death Zone"""
	print("Death Zone erreicht! Teleportiere Player", player_id, "zurück zum Spawn")
	
	_teleport_to_spawn()
	
	# STATS TRACKING: Death Zone fall also counts as death
	if is_multiplayer_authority():
		StatsTracker.player_died()
		print("StatsTracker: Player", player_id, "died in death zone - death recorded")
	
	take_damage()
	
	if is_multiplayer_authority():
		rpc("remote_death_zone_teleport")

func _teleport_to_spawn():
	"""Teleportiert den Spieler zurück zum Spawn Point"""
	var game_node = get_tree().get_current_scene()
	if game_node.has_method("get_spawn_position"):
		var spawn_index = 1 if player_id == 1 else 2
		var spawn_pos = game_node.get_spawn_position(spawn_index)
		
		global_position = spawn_pos
		velocity = Vector2.ZERO 
		
		print("Player", player_id, "zu Spawn teleportiert:", spawn_pos)
	else:
		global_position = Vector2(100, 100)
		velocity = Vector2.ZERO
		print("Player", player_id, "zu Fallback-Position teleportiert")

func _start_dash(input_dir: Vector2):
	is_dashing = true
	can_dash   = false

	var dir: Vector2 = Vector2(input_dir.x, 0) if input_dir.x != 0 else Vector2(facing, 0)
	velocity = dir.normalized() * dash_speed

	var t = Timer.new()
	t.one_shot  = true
	t.wait_time = dash_duration
	t.connect("timeout", Callable(self, "_end_dash"))
	add_child(t)
	t.start()

	var cd = Timer.new()
	cd.one_shot  = true
	cd.wait_time = dash_cooldown
	cd.connect("timeout", Callable(self, "_reset_dash"))
	add_child(cd)
	cd.start()

func _end_dash():
	is_dashing = false

func _reset_dash():
	if is_on_floor():
		can_dash = true

func _input(event):
	if not is_multiplayer_authority():
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not can_shoot_fireball:
			print("Fireball auf Cooldown!")
			return
		
		var spawn_pos = fireball_spawn_node.global_position
		var mouse_pos = get_global_mouse_position()
		var dir = (mouse_pos - spawn_pos).normalized()

		print("[FIREBALL] Shoot from: ", spawn_pos, " Dir: ", dir)

		# Starte Cooldown
		_start_fireball_cooldown()

		var ball = fireball_scene.instantiate()
		ball.global_position = spawn_pos
		ball.setup(dir, multiplayer.get_unique_id())

		world_root.add_child(ball)
		rpc("remote_spawn_fireball", spawn_pos, dir, multiplayer.get_unique_id())

func _start_fireball_cooldown():
	"""Startet den Fireball-Cooldown"""
	can_shoot_fireball = false
	
	var cooldown_timer = Timer.new()
	cooldown_timer.one_shot = true
	cooldown_timer.wait_time = fireball_cooldown
	cooldown_timer.connect("timeout", Callable(self, "_reset_fireball_cooldown"))
	add_child(cooldown_timer)
	cooldown_timer.start()
	
	print("Fireball-Cooldown gestartet:", fireball_cooldown, "Sekunden")

func _reset_fireball_cooldown():
	"""Setzt den Fireball-Cooldown zurück"""
	can_shoot_fireball = true
	print("Fireball-Cooldown beendet - Kann wieder schießen!")

@rpc("any_peer")
func remote_update_position(pos: Vector2, vel: Vector2, flip_h: bool):
	if is_multiplayer_authority():
		return
	global_position = pos
	velocity        = vel
	sprite.flip_h   = flip_h

@rpc("any_peer")
func remote_update_name(player_name: String, player_color: Color):
	if is_multiplayer_authority():
		return
	name_label.text = player_name
	name_label.add_theme_color_override("font_color", player_color)

@rpc("any_peer")
func remote_update_health(health_text: String):
	if is_multiplayer_authority():
		return
	health_label.text = health_text

@rpc("any_peer")
func remote_take_damage_sync(new_health: int):
	if is_multiplayer_authority():
		return
		
	if player_id != -1:
		PlayerNameManager.player_health[player_id] = new_health
		update_health_display()
		
		if new_health <= 0:
			# STATS TRACKING: Remote player died
			StatsTracker.player_died()
			print("StatsTracker: Remote Player", player_id, "died - death recorded")
			
			_award_kill_point()
			die_and_respawn()
		else:
			show_damage_effect()

@rpc("any_peer")
func remote_death_zone_teleport():
	"""Synchronisiert Death Zone Teleport für andere Clients"""
	if is_multiplayer_authority():
		return
	
	print("Remote: Player", player_id, "wurde aus Death Zone teleportiert")
	_teleport_to_spawn()

@rpc("any_peer")
func remote_spawn_fireball(pos: Vector2, dir: Vector2, shooter_id: int):
	if is_multiplayer_authority():
		return
	var ball = fireball_scene.instantiate()
	ball.global_position = pos
	ball.setup(dir, shooter_id)
	world_root.add_child(ball)

@rpc("any_peer")
func remote_take_damage():
	if is_multiplayer_authority():
		return
	take_damage()

func die_and_respawn():
	visible = false
	set_physics_process(false)
	
	await get_tree().create_timer(1.0).timeout
	
	if not GameManager.game_over:
		_teleport_to_spawn()
		
		PlayerNameManager.reset_player_health(player_id)
		update_health_display()
		
		can_shoot_fireball = true
		
		visible = true
		set_physics_process(true)
	else:
		print("Player", player_id, "bleibt tot - Spiel ist vorbei")
