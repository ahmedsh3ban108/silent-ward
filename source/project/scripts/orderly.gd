extends Node3D
## The Orderly. Built from primitives, never a model file, matching the browser
## build's proportions: hunched shoulders, arms past the knee, a head sunk
## between them. He patrols a graph, hears feet and light, and hunts.

signal caught(reason: String)

const SPEED_PATROL := 1.35
const SPEED_HUNT := 2.55
const SPEED_HUNT_CLOSE := 3.55
const SPEED_SEARCH := 1.50
const SIGHT_RANGE := 17.0

var NAV: Array[Vector2] = [
	Vector2(0.0, 6.0), Vector2(0.0, 2.6), Vector2(-6.5, 2.6), Vector2(6.0, 3.6),
	Vector2(-7.2, -4.6), Vector2(5.4, -4.6), Vector2(0.0, -6.2),
	Vector2(0.0, -9.5), Vector2(0.0, -13.0), Vector2(0.0, -17.0), Vector2(0.0, -20.4),
]
var edges: Array = []
var mode := "patrol"
var node := 10
var prev_node := 10
var wait := 2.0
var lost := 0.0
var search_t := 0.0
var known := Vector3.ZERO
var grace := 0.0
var reason := ""
var step_t := 0.0
var player: Node3D = null
var last_p := Vector3.ZERO
var active := true

var anim := 0.0
var spd := 0.0
var hunt_amt := 0.0
var _prev_pos := Vector3.ZERO
var hips: Node3D
var torso: Node3D
var head_p: Node3D
var arm_l: Node3D
var arm_r: Node3D
var elb_l: Node3D
var elb_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	last_p = player.global_position if player else global_position
	_build_body()
	_build_edges()
	visible = false

func _los(a: Vector3, b: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.collide_with_areas = false
	return space.intersect_ray(q).is_empty()

func _clear(a: Vector2, b: Vector2) -> bool:
	return _los(Vector3(a.x, 1.1, a.y), Vector3(b.x, 1.1, b.y))

func _build_edges() -> void:
	edges.resize(NAV.size())
	for i in NAV.size():
		edges[i] = []
	for i in NAV.size():
		for j in range(i + 1, NAV.size()):
			if _clear(NAV[i], NAV[j]):
				edges[i].append(j)
				edges[j].append(i)

func nearest(p: Vector2, want_sight: bool) -> int:
	var best := 0
	var bd := 1e9
	for i in NAV.size():
		if want_sight and not _clear(NAV[i], p):
			continue
		var d: float = NAV[i].distance_to(p)
		if d < bd:
			bd = d
			best = i
	return best

func path(from_i: int, to_i: int) -> Array:
	if from_i == to_i:
		return [to_i]
	var prev := {}
	var seen := {from_i: true}
	var q: Array = [from_i]
	while not q.is_empty():
		var n: int = q.pop_front()
		for m in edges[n]:
			if seen.has(m):
				continue
			seen[m] = true
			prev[m] = n
			q.append(m)
			if m == to_i:
				var out: Array = [to_i]
				var c: int = to_i
				while prev.has(c):
					c = prev[c]
					out.push_front(c)
				return out
	return [from_i]

func _physics_process(delta: float) -> void:
	if player == null or not active:
		return
	var p := player.global_position
	var speed_now: float = Vector2(p.x - last_p.x, p.z - last_p.z).length() / maxf(delta, 0.0001)
	last_p = p
	var running: bool = speed_now > 3.6 or (player.sprinting and speed_now > 0.6)
	var walking: bool = speed_now > 0.25
	var dist: float = Vector2(global_position.x - p.x, global_position.z - p.z).length()
	var sight: bool = dist < SIGHT_RANGE and _los(global_position + Vector3(0, 1.5, 0), p + Vector3(0, 1.5, 0))
	var noise: float = (3.4 if running else (1.2 if walking else 0.1)) + (1.7 if player.torch_on else 0.0) + (0.7 if player.nv_on else 0.0)
	var hear_r: float = 3.5 + noise * 3.2
	grace = maxf(0.0, grace - delta)
	var heard: bool = grace <= 0.0 and dist < hear_r and (noise > 1.0 or sight)

	if heard and (sight or noise > 2.2):
		if mode != "hunt":
			reason = "seen" if sight else ("run" if running else "torch")
		mode = "hunt"
		known = p
		lost = 0.0
	elif mode == "hunt":
		if sight and dist < SIGHT_RANGE:
			known = p
			lost = 0.0
		else:
			lost += delta
			if lost > (5.5 if walking else 3.2):
				mode = "search"
				search_t = 0.0
	if mode == "search":
		search_t += delta
		if search_t > 6.0:
			mode = "patrol"
			wait = 0.5

	var goal: Vector3
	var speed := SPEED_PATROL
	if mode == "hunt":
		goal = known
		speed = SPEED_HUNT_CLOSE if (sight and dist < 9.0) else SPEED_HUNT
		visible = true
	elif mode == "search":
		goal = known
		speed = SPEED_SEARCH
		visible = true
	else:
		visible = true
		if wait > 0.0:
			wait -= delta
			goal = global_position
		else:
			var here := NAV[node]
			if Vector2(global_position.x, global_position.z).distance_to(here) < 0.45:
				var opts: Array = []
				for n in edges[node]:
					if n != prev_node:
						opts.append(n)
				prev_node = node
				node = int(opts[randi() % opts.size()]) if opts.size() > 0 else int(edges[node][0])
				wait = 1.2 + randf() * 2.4
			goal = Vector3(NAV[node].x, 0.0, NAV[node].y)

	var target := Vector2(goal.x, goal.z)
	var here2 := Vector2(global_position.x, global_position.z)
	if goal != global_position and not _clear(here2, target):
		var from_i := nearest(here2, false)
		var to_i := nearest(target, false)
		var pp := path(from_i, to_i)
		var nx: int = pp[1] if pp.size() > 1 else pp[0]
		target = NAV[nx]
	var d := target - here2
	var ln: float = d.length()
	if ln > 0.06:
		var step: float = minf(ln, speed * delta)
		global_position.x += (d.x / ln) * step
		global_position.z += (d.y / ln) * step
		rotation.y = atan2(d.x, d.y)
		step_t += delta
		if step_t > (0.42 if speed > 2.4 else 0.62):
			step_t = 0.0
	_animate(delta)
	if dist < 1.05 and mode != "patrol":
		caught.emit("He found you.")

func _mat(c: Color, rough := 0.95, emis := Color(0, 0, 0), emis_e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emis_e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = emis_e
	return m

func _limb(parent: Node3D, at: Vector3, length: float, r_top: float, r_bot: float, mat: StandardMaterial3D, name_hint: String) -> Node3D:
	# A pivot at the joint; the mesh hangs down from it, so rotating the pivot
	# swings the limb like a real joint instead of sliding a box around.
	var pivot := Node3D.new()
	pivot.name = name_hint
	pivot.position = at
	parent.add_child(pivot)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = length
	cm.radial_segments = 10
	cm.rings = 2
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3(0, -length * 0.5, 0)
	pivot.add_child(mi)
	var joint := MeshInstance3D.new()
	var jm := SphereMesh.new()
	jm.radius = r_top * 1.06
	jm.height = r_top * 2.12
	jm.radial_segments = 10
	jm.rings = 6
	joint.mesh = jm
	joint.material_override = mat
	pivot.add_child(joint)
	return pivot

func _build_body() -> void:
	# Pale skin, drained scrubs, dried blood. The torch does the work; the albedo
	# has to be bright enough that a lit orderly reads as a person and not a hole.
	var scrubs := _mat(Color(0.205, 0.220, 0.180), 0.94)
	var scrubs_dark := _mat(Color(0.105, 0.112, 0.095), 0.96)
	var skin := _mat(Color(0.430, 0.375, 0.330), 0.86)
	var skin_dark := _mat(Color(0.245, 0.205, 0.180), 0.90)
	var blood := _mat(Color(0.150, 0.020, 0.015), 0.55)
	var mask_m := _mat(Color(0.470, 0.470, 0.430), 0.92)
	var eye := _mat(Color(0.010, 0.010, 0.012), 0.18)
	var hair := _mat(Color(0.045, 0.040, 0.035), 0.98)

	hips = Node3D.new()
	hips.name = "hips"
	hips.position = Vector3(0, 0.94, 0)
	add_child(hips)

	# --- legs: thigh, knee, shin, foot. Long and thin; he is not in a hurry.
	for side in [-1, 1]:
		var thigh := _limb(hips, Vector3(side * 0.115, 0, 0), 0.46, 0.085, 0.070, scrubs_dark, "thigh%d" % side)
		var knee := Node3D.new()
		knee.name = "knee%d" % side
		knee.position = Vector3(0, -0.46, 0)
		thigh.add_child(knee)
		var shin := _limb(knee, Vector3.ZERO, 0.44, 0.068, 0.052, scrubs_dark, "shin%d" % side)
		var foot := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.13, 0.075, 0.26)
		foot.mesh = fm
		foot.material_override = scrubs_dark
		foot.position = Vector3(0, -0.44 - 0.02, 0.06)
		knee.add_child(foot)
		if side < 0:
			leg_l = thigh
			knee_l = knee
		else:
			leg_r = thigh
			knee_r = knee

	# --- torso: pelvis, belly, chest tapering up to hunched shoulders.
	torso = Node3D.new()
	torso.name = "torso"
	hips.add_child(torso)
	var pelvis := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.19
	pm.height = 0.30
	pelvis.mesh = pm
	pelvis.material_override = scrubs_dark
	pelvis.scale = Vector3(1.0, 0.75, 0.85)
	pelvis.position = Vector3(0, 0.02, 0)
	torso.add_child(pelvis)
	var belly := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.185
	bm.height = 0.56
	belly.mesh = bm
	belly.material_override = scrubs
	belly.position = Vector3(0, 0.26, 0)
	belly.scale = Vector3(1.0, 1.0, 0.86)
	torso.add_child(belly)
	var chest := MeshInstance3D.new()
	var cm2 := CapsuleMesh.new()
	cm2.radius = 0.165
	cm2.height = 0.34
	chest.mesh = cm2
	chest.material_override = scrubs
	chest.position = Vector3(0, 0.50, 0.01)
	chest.scale = Vector3(1.06, 1.0, 0.82)
	torso.add_child(chest)
	# a soaked stain down the front, and a spatter on the belly
	var stain := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	stain.mesh = sm
	stain.material_override = blood
	stain.scale = Vector3(0.95, 1.15, 0.35)
	stain.position = Vector3(-0.02, 0.34, 0.155)
	torso.add_child(stain)
	for spot in [[0.11, 0.50, 0.13, 0.055], [-0.09, 0.20, 0.14, 0.040], [0.06, 0.60, 0.12, 0.032]]:
		var sp := MeshInstance3D.new()
		var spm := SphereMesh.new()
		spm.radius = spot[3]
		spm.height = spot[3] * 2.0
		sp.mesh = spm
		sp.material_override = blood
		sp.scale = Vector3(1.0, 1.0, 0.30)
		sp.position = Vector3(spot[0], spot[1], spot[2])
		torso.add_child(sp)

	# --- shoulders: a bar across the top, pushed up round the neck.
	var shoulder := MeshInstance3D.new()
	var shm := CapsuleMesh.new()
	shm.radius = 0.125
	shm.height = 0.48
	shoulder.mesh = shm
	shoulder.material_override = scrubs
	shoulder.rotation.z = PI / 2.0
	shoulder.scale = Vector3(1.0, 1.0, 0.80)
	shoulder.position = Vector3(0, 0.575, 0)
	torso.add_child(shoulder)
	for side in [-1, 1]:
		var cap := MeshInstance3D.new()
		var cpm := SphereMesh.new()
		cpm.radius = 0.132
		cpm.height = 0.264
		cap.mesh = cpm
		cap.material_override = scrubs
		cap.position = Vector3(side * 0.225, 0.560, 0)
		torso.add_child(cap)

	# --- neck and head, sunk between the shoulders and pushed forward.
	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.062
	nm.bottom_radius = 0.078
	nm.height = 0.12
	neck.mesh = nm
	neck.material_override = skin_dark
	neck.position = Vector3(0, 0.66, 0.01)
	torso.add_child(neck)
	head_p = Node3D.new()
	head_p.name = "head"
	head_p.position = Vector3(0, 0.705, 0.02)
	torso.add_child(head_p)
	var skull := MeshInstance3D.new()
	var skm := SphereMesh.new()
	skm.radius = 0.122
	skm.height = 0.244
	skull.mesh = skm
	skull.material_override = skin
	skull.scale = Vector3(1.0, 1.26, 1.12)
	skull.position = Vector3(0, 0.045, 0)
	head_p.add_child(skull)
	var jaw := MeshInstance3D.new()
	var jm2 := SphereMesh.new()
	jm2.radius = 0.082
	jm2.height = 0.164
	jaw.mesh = jm2
	jaw.material_override = skin
	jaw.scale = Vector3(1.0, 0.85, 1.05)
	jaw.position = Vector3(0, -0.038, 0.042)
	head_p.add_child(jaw)
	var brow := MeshInstance3D.new()
	var brm := BoxMesh.new()
	brm.size = Vector3(0.200, 0.032, 0.058)
	brow.mesh = brm
	brow.material_override = skin_dark
	brow.position = Vector3(0, 0.084, 0.126)
	head_p.add_child(brow)
	# eyes: wet black, set deep under the brow
	for side in [-1, 1]:
		var socket := MeshInstance3D.new()
		var so := SphereMesh.new()
		so.radius = 0.040
		so.height = 0.080
		socket.mesh = so
		socket.material_override = skin_dark
		socket.scale = Vector3(1.15, 1.0, 0.7)
		socket.position = Vector3(side * 0.047, 0.046, 0.130)
		head_p.add_child(socket)
		var eyeball := MeshInstance3D.new()
		var eb := SphereMesh.new()
		eb.radius = 0.024
		eb.height = 0.048
		eyeball.mesh = eb
		eyeball.material_override = eye
		eyeball.position = Vector3(side * 0.047, 0.046, 0.148)
		head_p.add_child(eyeball)
	# surgical mask over the mouth, dirty, tied behind
	var mk := MeshInstance3D.new()
	var mkm := BoxMesh.new()
	mkm.size = Vector3(0.150, 0.092, 0.080)
	mk.mesh = mkm
	mk.material_override = mask_m
	mk.position = Vector3(0, -0.052, 0.118)
	head_p.add_child(mk)
	var mk_stain := MeshInstance3D.new()
	var mksm := SphereMesh.new()
	mksm.radius = 0.045
	mksm.height = 0.09
	mk_stain.mesh = mksm
	mk_stain.material_override = blood
	mk_stain.scale = Vector3(1.0, 1.0, 0.25)
	mk_stain.position = Vector3(0.022, -0.062, 0.158)
	head_p.add_child(mk_stain)
	# thin hair, patchy, stuck down
	var hair_mi := MeshInstance3D.new()
	var hm3 := SphereMesh.new()
	hm3.radius = 0.125
	hm3.height = 0.250
	hair_mi.mesh = hm3
	hair_mi.material_override = hair
	hair_mi.scale = Vector3(1.02, 0.72, 1.10)
	hair_mi.position = Vector3(0, 0.108, -0.004)
	head_p.add_child(hair_mi)

	# --- arms: shoulder, elbow, hand. Long enough that the hands hang below the knee.
	for side in [-1, 1]:
		var upper := _limb(torso, Vector3(side * 0.278, 0.520, 0), 0.50, 0.056, 0.048, scrubs, "upper%d" % side)
		var elbow := Node3D.new()
		elbow.name = "elbow%d" % side
		elbow.position = Vector3(0, -0.50, 0)
		upper.add_child(elbow)
		var fore := _limb(elbow, Vector3.ZERO, 0.52, 0.047, 0.036, skin, "fore%d" % side)
		var hand := MeshInstance3D.new()
		var hnd := SphereMesh.new()
		hnd.radius = 0.052
		hnd.height = 0.115
		hand.mesh = hnd
		hand.material_override = skin
		hand.scale = Vector3(0.85, 1.35, 1.0)
		hand.position = Vector3(0, -0.52 - 0.03, 0)
		fore.add_child(hand)
		# fingers, hanging
		for f in 4:
			var fg := MeshInstance3D.new()
			var fgm := CylinderMesh.new()
			fgm.top_radius = 0.011
			fgm.bottom_radius = 0.008
			fgm.height = 0.10
			fgm.radial_segments = 6
			fg.mesh = fgm
			fg.material_override = skin
			fg.position = Vector3((f - 1.5) * 0.021, -0.52 - 0.115, 0.004)
			fg.rotation.x = 0.08 * (f - 1.5)
			fore.add_child(fg)
		if side < 0:
			arm_l = upper
			elb_l = elbow
		else:
			arm_r = upper
			elb_r = elbow

	_prev_pos = global_position

func _animate(delta: float) -> void:
	var d := global_position - _prev_pos
	_prev_pos = global_position
	spd = Vector2(d.x, d.z).length() / maxf(delta, 0.0001)
	if spd < 0.05:
		spd = 0.0
	hunt_amt = move_toward(hunt_amt, 1.0 if mode == "hunt" else (0.45 if mode == "search" else 0.0), delta * 2.2)
	anim += spd * delta * 3.1
	_apply_pose()

func pose(phase: float, hunt: float, walk: float) -> void:
	# debug/verification: freeze the rig in a given walk pose so a capture can be
	# compared frame to frame without waiting for him to walk into frame
	active = false
	visible = true
	mode = "patrol" if hunt < 0.5 else "hunt"
	anim = phase
	hunt_amt = hunt
	spd = walk
	_apply_pose()

func _apply_pose() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var amp: float = clampf(spd / 2.4, 0.0, 1.0)
	var s := sin(anim)
	var c := cos(anim)
	# legs: thigh swings, knee folds on the back half of the stride
	leg_l.rotation.x = -s * 0.52 * amp - hunt_amt * 0.06
	leg_r.rotation.x = s * 0.52 * amp - hunt_amt * 0.06
	knee_l.rotation.x = (0.10 + maxf(0.0, -c) * 0.95) * amp + hunt_amt * 0.18
	knee_r.rotation.x = (0.10 + maxf(0.0, c) * 0.95) * amp + hunt_amt * 0.18
	# arms swing opposite the legs; hunting, they come up and forward
	arm_l.rotation.x = s * 0.34 * amp - hunt_amt * 0.62
	arm_r.rotation.x = -s * 0.34 * amp - hunt_amt * 0.62
	arm_l.rotation.z = 0.11 + hunt_amt * 0.12
	arm_r.rotation.z = -0.11 - hunt_amt * 0.12
	elb_l.rotation.x = -(0.16 + absf(s) * 0.20 * amp + hunt_amt * 0.55)
	elb_r.rotation.x = -(0.16 + absf(c) * 0.20 * amp + hunt_amt * 0.55)
	# torso: forward lean that grows with the hunt, a bob on each step, a breath
	torso.rotation.x = -0.055 - hunt_amt * 0.30 + sin(anim * 2.0) * 0.018 * amp
	torso.rotation.z = sin(anim) * 0.030 * amp
	hips.position.y = 0.94 + sin(anim * 2.0 + 0.6) * 0.022 * amp - hunt_amt * 0.045
	# head: hanging, with an unnatural slow sway and a twitch
	var sway := sin(t * 0.9) * 0.10 + sin(t * 3.1) * 0.035
	head_p.rotation.x = 0.10 + hunt_amt * 0.30 + sin(anim * 2.0) * 0.02 * amp
	head_p.rotation.z = sway * (1.0 + hunt_amt * 0.8)
	head_p.rotation.y = sin(t * 0.5) * 0.12
