# Player.gd
extends CharacterBody2D

# ——— Export‐Variablen ———
@export var dash_speed:    float = 1900.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.5
@export var fireball_scene: PackedScene

# ——— Konstanten für Bewegung ———
const SPEED      = 1200.0
const GRAVITY    = 1500.0
const JUMP_FORCE = -900.0

# ——— Status‐Variablen ———
var can_dash:   bool = true
var is_dashing: bool = false
var facing:     int  = 1    # 1 = rechts, -1 = links

# ——— Onready‐Verweise auf Kinder ———
@onready var sprite: AnimatedSprite2D        = $"AnimatedSprite2D"
@onready var fireball_spawn_node: Marker2D  = $"FireballSpawnPoint"
@onready var world_root = get_tree().get_current_scene()

func _physics_process(delta):
	if not is_multiplayer_authority():
		return

	# 1) Eingabe für Laufen und Sprite‐Flip
	var input_dir = Vector2.ZERO
	if Input.is_action_pressed("ui_right"):
		input_dir.x = 1
	elif Input.is_action_pressed("ui_left"):
		input_dir.x = -1

	if input_dir.x != 0:
		facing = input_dir.x
		sprite.flip_h = (facing < 0)  # flip_h = true, wenn nach links zeigend

	# 2) Dash‐Logik
	if is_dashing:
		move_and_slide()
		return

	# 3) Springen / Dash mit ui_accept (z.B. Leertaste)
	if Input.is_action_just_pressed("ui_accept"):
		if is_on_floor():
			velocity.y = JUMP_FORCE
			can_dash = true
		elif can_dash:
			_start_dash(input_dir)
			return

	# 4) Normale Physik (Schwerkraft + horizontale Geschwindigkeit)
	velocity.y += GRAVITY * delta
	velocity.x = input_dir.x * SPEED

	# 5) Anwenden & Netzwerk‐Sync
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


# ——— Input für Feuerball ———
func _input(event):
	if not is_multiplayer_authority():
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# 1) Verwende die globale Position des Fireball‐Markers:
		var spawn_pos = fireball_spawn_node.global_position

		# 2) Flugrichtung in Richtung Mauszeiger
		var mouse_pos = get_global_mouse_position()
		var dir = (mouse_pos - spawn_pos).normalized()

		print("[FIREBALL] Shoot from: ", spawn_pos, " Dir: ", dir)

		# 3) Fireball lokal instanziieren
		var ball = fireball_scene.instantiate()
		ball.global_position = spawn_pos
		ball.setup(dir, multiplayer.get_unique_id())

		# 4) Fireball unter das Root‐Level hängen
		world_root.add_child(ball)

		# 5) RPC‐Aufruf an alle anderen Clients
		rpc("remote_spawn_fireball", spawn_pos, dir, multiplayer.get_unique_id())


@rpc("any_peer")
func remote_update_position(pos: Vector2, vel: Vector2, flip_h: bool):
	if is_multiplayer_authority():
		return
	global_position = pos
	velocity        = vel
	sprite.flip_h   = flip_h


@rpc("any_peer")
func remote_spawn_fireball(pos: Vector2, dir: Vector2, shooter_id: int):
	if is_multiplayer_authority():
		return
	var ball = fireball_scene.instantiate()
	ball.global_position = pos
	ball.setup(dir, shooter_id)
	world_root.add_child(ball)


func die_and_respawn():
	visible = false
	set_physics_process(false)
	await get_tree().create_timer(1.0).timeout
	global_position = Vector2(100, 100)
	velocity        = Vector2.ZERO
	visible         = true
	set_physics_process(true)
