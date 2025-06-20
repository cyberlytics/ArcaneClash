extends CharacterBody2D

@export var dash_speed:    float = 1900.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.5
@export var fireball_scene: PackedScene

const SPEED      = 1200.0
const GRAVITY    = 1500.0
const JUMP_FORCE = -900.0

var can_dash:   bool = true
var is_dashing: bool = false
var facing:     int  = 1   
var player_id:  int  = -1

@onready var sprite: AnimatedSprite2D        = $"AnimatedSprite2D"
@onready var fireball_spawn_node: Marker2D  = $"FireballSpawnPoint"
@onready var name_label: Label              = $"NameLabel"
@onready var health_label: Label            = $"HealthLabel"  
@onready var world_root = get_tree().get_current_scene()

func _ready():
	if name.begins_with("Player_"):
		player_id = int(name.split("_")[1])
	
	print("Player._ready(): ID=", player_id, ", Authority=", get_multiplayer_authority())
	
	# Label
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
	
	# Schrift
	var font_size = 87
	name_label.add_theme_font_size_override("font_size", font_size)
	
	# Styling
	name_label.add_theme_color_override("font_color", Color.WHITE)
	name_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	name_label.add_theme_constant_override("shadow_offset_x", 3)
	name_label.add_theme_constant_override("shadow_offset_y", 3)
	name_label.add_theme_color_override("font_outline_color", Color.BLACK)
	name_label.add_theme_constant_override("outline_size", 3)

func setup_health_label():
	# Health Label
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	
	var font_size = 48
	health_label.add_theme_font_size_override("font_size", font_size)
	
	health_label.add_theme_color_override("font_color", Color.RED)
	health_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	health_label.add_theme_constant_override("shadow_offset_x", 2)
	health_label.add_theme_constant_override("shadow_offset_y", 2)
	health_label.add_theme_color_override("font_outline_color", Color.BLACK)
	health_label.add_theme_constant_override("outline_size", 2)

func update_name_display():
	if player_id != -1:
		var player_name = PlayerNameManager.get_player_name(player_id)
		name_label.text = player_name
		print("Player", player_id, "name updated to:", player_name)
		rpc("remote_update_name", player_name)

func update_health_display():
	if player_id != -1:
		var health = PlayerNameManager.get_player_health(player_id)
		var health_text = "♥".repeat(health)
		health_label.text = health_text
		rpc("remote_update_health", health_text)

func take_damage():
	if player_id != -1:
		var remaining_health = PlayerNameManager.damage_player(player_id)
		update_health_display()
		
		if remaining_health <= 0:
			die_and_respawn()
		else:
			show_damage_effect()

func show_damage_effect():
	sprite.modulate = Color.RED
	await get_tree().create_timer(0.2).timeout
	sprite.modulate = Color.WHITE

func _physics_process(delta):
	if not is_multiplayer_authority():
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
		var spawn_pos = fireball_spawn_node.global_position
		var mouse_pos = get_global_mouse_position()
		var dir = (mouse_pos - spawn_pos).normalized()

		print("[FIREBALL] Shoot from: ", spawn_pos, " Dir: ", dir)

		var ball = fireball_scene.instantiate()
		ball.global_position = spawn_pos
		ball.setup(dir, multiplayer.get_unique_id())

		world_root.add_child(ball)
		rpc("remote_spawn_fireball", spawn_pos, dir, multiplayer.get_unique_id())

@rpc("any_peer")
func remote_update_position(pos: Vector2, vel: Vector2, flip_h: bool):
	if is_multiplayer_authority():
		return
	global_position = pos
	velocity        = vel
	sprite.flip_h   = flip_h

@rpc("any_peer")
func remote_update_name(player_name: String):
	if is_multiplayer_authority():
		return
	name_label.text = player_name

@rpc("any_peer")
func remote_update_health(health_text: String):
	if is_multiplayer_authority():
		return
	health_label.text = health_text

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
	
	var game_node = get_tree().get_current_scene()
	if game_node.has_method("get_spawn_position"):
		var spawn_index = 1 if player_id == 1 else 2
		global_position = game_node.get_spawn_position(spawn_index)
	else:
		global_position = Vector2(100, 100)  # Fallback
	
	velocity = Vector2.ZERO
	
	# Health zurücksetzen nach Respawn
	PlayerNameManager.reset_player_health(player_id)
	update_health_display()
	
	visible = true
	set_physics_process(true)
