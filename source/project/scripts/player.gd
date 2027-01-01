extends CharacterBody3D
## Adam. Walking, looking, the torch and its battery, night vision.
## Numbers carried over from the browser build (ward.js): walk 3.4 m/s, sprint
## 1.85x, crouch 0.5x, eye at 1.7 standing, torch cell lasts 300s, NV 115s.

signal battery_changed(value: float)
signal torch_changed(on: bool)
signal nv_changed(on: bool)
signal toast(text: String)
signal pickup_taken()

const WALK := 3.4
const SPRINT_MUL := 1.85
const CROUCH_MUL := 0.5
const EYE := 1.70
const EYE_CROUCH := 1.12
const TORCH_LIFE := 300.0
const NV_LIFE := 115.0

@onready var head: Node3D = $Head
@onready var cam: Camera3D = $Head/Camera3D
@onready var torch: SpotLight3D = $Head/Camera3D/Torch
@onready var spill: SpotLight3D = $Head/Camera3D/Spill
var beam: Node3D = null
var body: Node3D = null
var motes: Node3D = null

var yaw := 0.0
var pitch := 0.0
var sens_h := 1.0
var sens_v := 1.0
var ui_block := false
var battery := 1.0
var torch_on := true
var nv_on := false
var sprinting := false
var stamina := 1.0
var crouching := false
var dead := false
var can_look := false
var joy := Vector2.ZERO          # filled by the on-screen stick
var bob := 0.0
var near_battery: Node3D = null
var reading := false
var spawn := Vector3.ZERO
var spawn_yaw := 0.0

func _ready() -> void:
	beam = preload("res://scripts/beam.gd").new()
	beam.name = "Beam"
	torch.add_child(beam)
	motes = preload("res://scripts/motes.gd").new()
	motes.name = "Motes"
	torch.add_child(motes)
	spawn = global_position
	spawn_yaw = yaw
	rotation.y = yaw
	_apply_lights()
	if DisplayServer.get_name() != "headless" and not DisplayServer.is_touchscreen_available():
		pass  # mouse is captured on the first click, see _unhandled_input

func reset_to_spawn() -> void:
	global_position = spawn
	yaw = spawn_yaw
	pitch = 0.0
	rotation.y = yaw
	head.rotation.x = 0.0
	velocity = Vector3.ZERO
	dead = false
	stamina = 1.0

func respawn_at(pos: Vector3, y: float) -> void:
	global_position = pos
	yaw = y
	pitch = 0.0
	rotation.y = yaw
	head.rotation.x = 0.0
	velocity = Vector3.ZERO
	dead = false
	stamina = 1.0

func set_look(on: bool) -> void:
	can_look = on
	if on and not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Touch look: the HUD hands over the drag of whatever finger is not on the
## stick, in pixels, so it uses the same sensitivity as the mouse.
func look(d: Vector2) -> void:
	if not can_look or d == Vector2.ZERO:
		return
	yaw -= d.x * 0.0026 * sens_h
	pitch = clampf(pitch - d.y * 0.0026 * sens_v, -1.15, 1.15)
	rotation.y = yaw
	head.rotation.x = pitch

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and can_look:
		var rel: Vector2 = event.relative
		yaw -= rel.x * 0.0026 * sens_h
		pitch = clampf(pitch - rel.y * 0.0026 * sens_v, -1.15, 1.15)
		rotation.y = yaw
		head.rotation.x = pitch
	elif event is InputEventMouseButton and event.pressed and not can_look:
		pass
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F:
				toggle_torch()
			KEY_N:
				toggle_nv()
			KEY_E:
				try_pickup()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func toggle_torch() -> void:
	if dead:
		return
	if battery <= 0.001:
		toast.emit("The cell is dead.")
		return
	torch_on = not torch_on
	_apply_lights()
	torch_changed.emit(torch_on)

func toggle_nv() -> void:
	if dead:
		return
	if battery <= 0.001:
		toast.emit("The cell is dead.")
		return
	nv_on = not nv_on
	_apply_lights()
	nv_changed.emit(nv_on)

func _apply_lights() -> void:
	var lit := torch_on and battery > 0.001
	torch.visible = lit
	spill.visible = lit
	if beam != null:
		beam.visible = lit
	if motes != null:
		motes.visible = lit

func add_battery() -> void:
	battery = 1.0
	_apply_lights()
	battery_changed.emit(battery)
	toast.emit("A fresh cell. The light is back.")

func try_pickup() -> void:
	if near_battery and is_instance_valid(near_battery):
		near_battery.queue_free()
		near_battery = null
		add_battery()
		pickup_taken.emit()

func _physics_process(delta: float) -> void:
	if dead or reading or ui_block:
		return
	# ---- look from the stick-free half of the screen is handled in _unhandled_input
	var input_dir := joy
	# radial dead zone of 0.10, rescaled: small thumb movements still register
	var jl := input_dir.length()
	if jl < 0.10:
		input_dir = Vector2.ZERO
	else:
		input_dir = input_dir.normalized() * minf(1.0, (jl - 0.10) / 0.90)
	if input_dir.length() < 0.02:
		input_dir = Vector2(
			(1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0),
			(1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0))
	var mag: float = clampf(input_dir.length(), 0.0, 1.0)

	if Input.is_physical_key_pressed(KEY_C):
		crouching = not crouching
	var want_sprint := (Input.is_physical_key_pressed(KEY_SHIFT) or sprinting) and mag > 0.25
	if want_sprint and stamina > 0.02:
		sprinting = true
		stamina = maxf(0.0, stamina - delta / 9.0)
	else:
		sprinting = false
		stamina = minf(1.0, stamina + delta / 14.0)

	var speed := WALK * (1.0 if mag > 0.6 else 0.72)
	if sprinting:
		speed *= SPRINT_MUL
	if crouching:
		speed *= CROUCH_MUL
	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
	dir.y = 0.0
	if dir.length() > 0.001:
		dir = dir.normalized() * mag
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
		if Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = 4.0
	move_and_slide()
	if body == null:
		body = preload("res://scripts/playerbody.gd").new()
		add_child(body)

	# ---- head bob and crouch eye height
	var moving := Vector2(velocity.x, velocity.z).length()
	bob += delta * moving * 2.1
	var target_eye := EYE_CROUCH if crouching else EYE
	head.position.y = lerpf(head.position.y, target_eye, delta * 8.0) + sin(bob) * 0.026 * clampf(moving / 3.0, 0.0, 1.0)
	if body != null:
		body.drive(moving, sprinting, crouching)

	# ---- the cell drains: the torch in 300s, night vision in 115s
	if (torch_on and battery > 0.0) or nv_on:
		var rate := 1.0 / (NV_LIFE if nv_on else TORCH_LIFE)
		battery = maxf(0.0, battery - delta * rate)
		battery_changed.emit(battery)
		if battery <= 0.001:
			torch_on = false
			nv_on = false
			_apply_lights()
			torch_changed.emit(false)
			nv_changed.emit(false)
			toast.emit("The light dies.")

	# ---- the nearest cell, so the HUD can offer it
	near_battery = null
	var best := 2.2
	for b in get_tree().get_nodes_in_group("battery"):
		var d: float = global_position.distance_to(b.global_position)
		if d < best:
			best = d
			near_battery = b
