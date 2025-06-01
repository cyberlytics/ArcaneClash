extends CharacterBody2D

# ——— Movement Settings ———
const SPEED      = 500.0
const GRAVITY    = 1200.0
const JUMP_FORCE = -600.0

# ——— Dash Settings ———
@export var dash_speed:    float = 800.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.5

@export var fireball_scene: PackedScene

var can_dash:   bool = true
var is_dashing: bool = false
var facing:     int  = 1    # 1 = rechts, -1 = links

func _physics_process(delta):
	if not is_multiplayer_authority():
		return

	# 1) Input & facing
	var input_dir = Vector2.ZERO
	if Input.is_action_pressed("ui_right"):
		input_dir.x = 1
	elif Input.is_action_pressed("ui_left"):
		input_dir.x = -1

	if input_dir.x != 0:
		facing = input_dir.x
		$Sprite2D.flip_h = (facing > 0)

	# 2) Dash-Logik
	if is_dashing:
		move_and_slide()
		return

	# 3) Jump / Dash mit ui_accept
	if Input.is_action_just_pressed("ui_accept"):
		if is_on_floor():
			velocity.y = JUMP_FORCE
			can_dash = true
		elif can_dash:
			_start_dash(input_dir)
			return

	# 4) Normale Physik
	velocity.y += GRAVITY * delta
	velocity.x = input_dir.x * SPEED

	# 5) Anwenden & Sync (Fireball logic moved to _input)
	move_and_slide()
	rpc("remote_update_position", global_position, velocity, $Sprite2D.flip_h)

func _start_dash(input_dir: Vector2):
	is_dashing = true
	can_dash   = false

	var dir: Vector2
	if input_dir.x != 0:
		dir = Vector2(input_dir.x, 0)
	else:
		dir = Vector2(facing, 0)

	velocity = dir.normalized() * dash_speed

	var t = Timer.new()
	t.one_shot   = true
	t.wait_time  = dash_duration
	t.connect("timeout", Callable(self, "_end_dash"))
	add_child(t)
	t.start()

	var cd = Timer.new()
	cd.one_shot   = true
	cd.wait_time  = dash_cooldown
	cd.connect("timeout", Callable(self, "_reset_dash"))
	add_child(cd)
	cd.start()

func _end_dash():
	is_dashing = false

func _reset_dash():
	if is_on_floor():
		can_dash = true

# ——— Input for Fireball ———
func _input(event):
	if not is_multiplayer_authority(): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		shoot_fireball_towards(get_global_mouse_position())

# ——— Fireball Methods ———
func get_collision_center() -> Vector2:
	# Gibt den Mittelpunkt der CollisionShape2D relativ zur Welt zurück
	if $CollisionShape2D.shape is RectangleShape2D:
		# For a RectangleShape2D, global_position is its origin (usually top-left).
		# To get the center, we add half of its size.
		return $CollisionShape2D.global_position + $CollisionShape2D.shape.size / 2.0
	elif $CollisionShape2D.shape is CircleShape2D:
		# For a CircleShape2D, global_position is already its center.
		return $CollisionShape2D.global_position
	else:
		# Fallback: Player-Mittelpunkt (origin of the CharacterBody2D)
		# This might not be the visual center, but it's a fallback.
		return global_position

func shoot_fireball_towards(target_pos: Vector2):
	var spawn_pos = get_collision_center()
	var dir = (target_pos - spawn_pos).normalized()
	var ball = fireball_scene.instantiate()
	ball.global_position = spawn_pos
	ball.setup(dir, multiplayer.get_unique_id())
	get_parent().add_child(ball)
	rpc("remote_spawn_fireball", spawn_pos, dir, multiplayer.get_unique_id())

# ——— Networked RPCs ———

@rpc("any_peer")
func remote_update_position(pos: Vector2, vel: Vector2, flip_h: bool):
	if is_multiplayer_authority(): return
	global_position = pos
	velocity        = vel
	$Sprite2D.flip_h = flip_h

@rpc("any_peer")
func remote_spawn_fireball(pos: Vector2, dir: Vector2, shooter_id: int):
	if is_multiplayer_authority(): return # Don't spawn if we are the authority, we already did.
	var ball = fireball_scene.instantiate()
	ball.global_position = pos
	ball.setup(dir, shooter_id)
	get_parent().add_child(ball)

# ——— Player State ———
func die_and_respawn():
	visible = false
	set_physics_process(false)
	await get_tree().create_timer(1.0).timeout
	global_position = Vector2(100, 100)  # dein Spawnpunkt
	velocity = Vector2.ZERO
	visible = true
	set_physics_process(true)
