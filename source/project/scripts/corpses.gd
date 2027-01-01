extends Node
## The people who were here when it happened.
##
## Each body is the skinned humanoid from corpsebody.gd: a Skeleton3D with a
## humanoid chain, posed by hand. They are placed by hand too, mostly under
## something or behind something, and only one of them is out in the open with
## its face to the room, in the corner the lamp does not reach.

const Body := preload("res://scripts/corpsebody.gd")

const PLACES := [
	# under a sheet on the near ward bed, one foot out from the edge
	{"kind": "shroud_bed", "pos": Vector3(-7.62, 0.72, -13.05), "yaw": 0.0, "len": 1.52, "pool": 0.0},
	# face down on the ward floor, half under the second bed
	{"kind": "face_down", "pos": Vector3(-6.62, 0.02, -16.45), "yaw": 1.35, "pool": 0.0},
	# curled behind the bedside cabinet in the ward
	{"kind": "curled", "pos": Vector3(-3.95, 0.02, -17.95), "yaw": -0.85, "pool": 1.05},
	# face down in the records office, behind the desk
	{"kind": "face_down", "pos": Vector3(5.25, 0.02, -18.70), "yaw": 2.05, "pool": 1.00},
	# face down on the reception floor, behind the counter
	{"kind": "face_down", "pos": Vector3(-5.60, 0.02, -2.95), "yaw": 0.35, "pool": 1.10},
	# the one body in the open, face up, in the ward's dark corner
	{"kind": "face_up", "pos": Vector3(-8.25, 0.02, -16.85), "yaw": -1.30, "pool": 1.25},
]

var gore: Node = null

func _ready() -> void:
	await get_tree().create_timer(0.8).timeout
	build()

func _mat(c: Color, rough := 0.97) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _part(parent: Node3D, at: Vector3, size: Vector3, rot: Vector3, mat: Material, kind := "box") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if kind == "capsule":
		var cm := CapsuleMesh.new()
		cm.radius = size.x
		cm.height = size.y
		cm.radial_segments = 14
		mi.mesh = cm
	elif kind == "sphere":
		var sm := SphereMesh.new()
		sm.radius = size.x
		sm.height = size.y
		sm.radial_segments = 14
		sm.rings = 9
		mi.mesh = sm
	else:
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _shroud_body(len: float) -> Node3D:
	var cloth := _mat(Color(0.016, 0.016, 0.015))
	var blood := _mat(Color(0.026, 0.003, 0.003), 0.6)
	var skin := _mat(Color(0.045, 0.038, 0.034), 0.92)
	var n := Node3D.new()
	var form := _part(n, Vector3(0, 0.20, 0), Vector3(0.19, len + 0.30, 0), Vector3(-PI / 2.0, 0, 0), cloth, "capsule")
	form.scale = Vector3(1.0, 1.0, 0.86)
	_part(n, Vector3(0, 0.235, -len * 0.16), Vector3(0.20, 0.34, 0), Vector3(-PI / 2.0, 0, 0), cloth, "capsule").scale = Vector3(1.0, 1.0, 0.62)
	_part(n, Vector3(0, 0.215, -len * 0.5 - 0.04), Vector3(0.115, 0.23, 0.20), Vector3.ZERO, cloth, "sphere")
	for s in [-1.0, 1.0]:
		_part(n, Vector3(s * 0.075, 0.13, len * 0.5 + 0.02), Vector3(0.075, 0.15, 0.16), Vector3.ZERO, cloth, "sphere")
	for i in 3:
		var z := -len * 0.30 + float(i) * len * 0.28
		_part(n, Vector3(0.0, 0.325 - float(i) * 0.012, z), Vector3(0.40, 0.028, 0.07), Vector3(0, 0, 0.05 * float(i - 1)), cloth)
	_part(n, Vector3(0.02, 0.330, -len * 0.14), Vector3(0.115, 0.10, 0.022), Vector3.ZERO, blood, "sphere").scale = Vector3(1.0, 1.25, 0.35)
	_part(n, Vector3(0.175, 0.20, -len * 0.10), Vector3(0.055, 0.26, 0.010), Vector3(0, 0, 0.06), blood)
	var foot := _part(n, Vector3(0.085, 0.075, len * 0.5 + 0.12), Vector3(0.085, 0.075, 0.20), Vector3(0.16, 0.18, 0.0), skin)
	return n

## Bodies are parked. The mesh, the skeleton and the poses stay in
## corpsebody.gd and are correct now, but nothing in the level shows one: the
## rig gets proven on her first. The blood pools stay where they were.
const BODIES_IN_LEVEL := false

func build() -> void:
	for d in PLACES:
		var p: Vector3 = d["pos"]
		var yaw: float = float(d["yaw"])
		if not BODIES_IN_LEVEL:
			if float(d["pool"]) > 0.0 and gore != null:
				gore.add_pool(Vector3(p.x, p.y + 0.002, p.z), float(d["pool"]) * 0.85, 0.88, yaw + 0.7)
			continue
		if String(d["kind"]) == "shroud_bed":
			var node := _shroud_body(float(d["len"]))
			node.position = Vector3(p.x, p.y + 0.10, p.z)
			node.rotation = Vector3(0, yaw, 0)
			add_child(node)
			continue
		var b := Body.new()
		add_child(b)
		b.build(String(d["kind"]))
		var tip: float = -PI / 2.0 if String(d["kind"]) == "face_up" else (PI / 2.0 if String(d["kind"]) == "face_down" else 0.0)
		b.rotation = Vector3(tip, yaw, 0.0)
		b.position = Vector3(p.x, p.y + (0.10 if tip != 0.0 else 0.0), p.z)
		if float(d["pool"]) > 0.0 and gore != null:
			gore.add_pool(Vector3(p.x, p.y + 0.002, p.z), float(d["pool"]) * 0.85, 0.88, yaw + 0.7)
	print("[SW] corpses placed: ", PLACES.size())
