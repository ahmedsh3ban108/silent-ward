extends Node3D
## The two doors off the corridor. They are real doors: hinged at one edge,
## they swing, and their collider goes with them. Ward 13 is open, the records
## office is locked until he has the key.

const OPEN_ANGLE := 1.62

const DATA := [
	{"id": "ward13", "hinge": Vector3(-1.72, 0.0, -15.30), "zsign": 1.0, "locked": false, "needs": ""},
	{"id": "records", "hinge": Vector3(1.72, 0.0, -18.80), "zsign": 1.0, "locked": true, "needs": "recordsKey"},
]

var doors: Array = []
var wood: StandardMaterial3D

func _ready() -> void:
	wood = StandardMaterial3D.new()
	wood.albedo_color = Color(0.055, 0.062, 0.058)
	wood.roughness = 0.95
	wood.metallic = 0.0
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.35, 0.36, 0.37)
	metal.roughness = 0.55
	metal.metallic = 0.5
	for d in DATA:
		var hinge := Node3D.new()
		hinge.position = d["hinge"]
		add_child(hinge)
		var leaf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 2.38, 1.56)
		leaf.mesh = bm
		leaf.material_override = wood
		leaf.position = Vector3(0.0, 1.19, 0.78 * float(d["zsign"]))
		hinge.add_child(leaf)
		var handle := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		handle.mesh = sm
		handle.material_override = metal
		handle.position = Vector3(0.075, 1.05, 1.42 * float(d["zsign"]))
		hinge.add_child(handle)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		hinge.add_child(body)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.09, 2.38, 1.56)
		cs.shape = sh
		cs.position = Vector3(0.0, 1.19, 0.78 * float(d["zsign"]))
		body.add_child(cs)
		doors.append({
			"id": d["id"], "hinge": hinge, "body": body, "locked": d["locked"],
			"needs": d["needs"], "open": false, "angle": 0.0, "target": 0.0,
			"centre": Vector3(d["hinge"].x, 1.2, d["hinge"].z + 0.78 * float(d["zsign"])),
		})

func _process(delta: float) -> void:
	for d in doors:
		if absf(d["angle"] - d["target"]) > 0.002:
			d["angle"] = lerpf(d["angle"], d["target"], clampf(delta * 6.0, 0.0, 1.0))
			(d["hinge"] as Node3D).rotation.y = d["angle"]

## The door within reach, or null.
func near(p: Vector3, radius := 2.4):
	var best = null
	var bd := radius
	for d in doors:
		var dist: float = p.distance_to(d["centre"])
		if dist < bd:
			bd = dist
			best = d
	return best

func label(d) -> String:
	if d == null:
		return ""
	if d["open"]:
		return "CLOSE"
	if d["locked"]:
		return "LOCKED"
	return "OPEN"

func use(d, has_key: bool) -> String:
	if d == null:
		return ""
	if d["locked"] and not has_key:
		return "It's locked."
	if d["locked"] and has_key:
		d["locked"] = false
		_swing(d)
		return "The key turns."
	_swing(d)
	return ""

func _swing(d) -> void:
	d["open"] = not d["open"]
	d["target"] = OPEN_ANGLE if d["open"] else 0.0
	(d["body"] as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED if d["open"] else Node.PROCESS_MODE_INHERIT
	# a disabled body still collides; drop its shapes instead
	for c in (d["body"] as Node).get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = d["open"]
	(d["body"] as Node).visible = true
