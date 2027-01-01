extends Node3D
## One dead body, built the same way the nurse is: a real Skeleton3D with a
## humanoid chain and one skinned mesh, then posed. Anatomy in the mesh, not
## boxes: skull with a jaw and brow, ribcage, pelvis, spine, shoulders, hands
## with fingers. Near-black, matte, so the light catches a shoulder and a hand
## and nothing else.

const HIP_Y := 0.94
const THIGH_L := 0.46
const SHIN_L := 0.44
const UPPERARM_L := 0.30
const FOREARM_L := 0.28

var skeleton: Skeleton3D
var bones := {}
var _groups := {}

func _mat(c: Color, rough := 0.96) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _add_bone(nm: String, parent: String, at: Vector3) -> void:
	var i := skeleton.get_bone_count()
	skeleton.add_bone(nm)
	if parent != "":
		skeleton.set_bone_parent(i, skeleton.find_bone(parent))
	skeleton.set_bone_rest(i, Transform3D(Basis(), at))
	bones[nm] = i

func _build_skeleton() -> void:
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	_add_bone("hips", "", Vector3(0, HIP_Y, 0))
	_add_bone("spine", "hips", Vector3(0, 0.15, 0))
	_add_bone("chest", "spine", Vector3(0, 0.20, 0))
	_add_bone("neck", "chest", Vector3(0, 0.14, 0))
	_add_bone("head", "neck", Vector3(0, 0.09, 0))
	for s in ["l", "r"]:
		var sx := -1.0 if s == "l" else 1.0
		_add_bone("clav_" + s, "chest", Vector3(sx * 0.075, 0.10, 0))
		_add_bone("upperarm_" + s, "clav_" + s, Vector3(sx * 0.085, -0.02, 0))
		_add_bone("forearm_" + s, "upperarm_" + s, Vector3(0, -UPPERARM_L, 0))
		_add_bone("hand_" + s, "forearm_" + s, Vector3(0, -FOREARM_L, 0))
		_add_bone("thigh_" + s, "hips", Vector3(sx * 0.095, -0.02, 0))
		_add_bone("shin_" + s, "thigh_" + s, Vector3(0, -THIGH_L, 0))
		_add_bone("foot_" + s, "shin_" + s, Vector3(0, -SHIN_L, 0))
	skeleton.reset_bone_poses()

func _g(key: String) -> Dictionary:
	if not _groups.has(key):
		_groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
			"b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array(), "next": 0}
	return _groups[key]

func _add(key: String, mesh: Mesh, xform: Transform3D, bone: String) -> void:
	var arr: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var g := _g(key)
	var base: int = g["next"]
	var bi: int = bones[bone]
	var nb := xform.basis.inverse().transposed()
	for k in verts.size():
		g["v"].append(xform * verts[k])
		g["n"].append((nb * norms[k]).normalized() if k < norms.size() else Vector3.UP)
		g["uv"].append(Vector2.ZERO)
		# Godot 4 wants four bone indices and four weights per vertex
		g["b"].append(bi)
		g["b"].append(0)
		g["b"].append(0)
		g["b"].append(0)
		g["w"].append(1.0)
		g["w"].append(0.0)
		g["w"].append(0.0)
		g["w"].append(0.0)
	if idx.size() == 0:
		for k in verts.size():
			g["i"].append(base + k)
	else:
		for k in idx:
			g["i"].append(base + k)
	g["next"] = base + verts.size()

func _sph(r: float, seg := 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = 8
	return m

func _cyl(a: float, b: float, h: float, seg := 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = a
	m.bottom_radius = b
	m.height = h
	m.radial_segments = seg
	m.rings = 2
	return m

func _bx(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m

func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis(), p)

func _build_mesh() -> void:
	var flesh := _mat(Color(0.020, 0.017, 0.015), 0.95)
	var cloth := _mat(Color(0.014, 0.013, 0.012), 0.97)
	var dark := _mat(Color(0.008, 0.007, 0.006), 0.98)
	var blood := _mat(Color(0.026, 0.003, 0.003), 0.60)

	# pelvis and spine
	_add("cloth", _sph(0.135), Transform3D(Basis().scaled(Vector3(1.25, 0.75, 0.95)), Vector3(0, HIP_Y + 0.02, 0)), "hips")
	_add("flesh", _cyl(0.045, 0.055, 0.30, 8), _at(Vector3(0, HIP_Y + 0.18, -0.02)), "spine")
	# ribcage: narrow at the waist, wide at the shoulders, flattened front to back
	_add("cloth", _sph(0.175), Transform3D(Basis().scaled(Vector3(1.15, 1.25, 0.72)), Vector3(0, HIP_Y + 0.35, 0.005)), "chest")
	_add("cloth", _sph(0.115), Transform3D(Basis().scaled(Vector3(1.1, 0.7, 0.8)), Vector3(0, HIP_Y + 0.16, 0.0)), "spine")
	# collarbones and the top of the back
	for s in [-1.0, 1.0]:
		_add("cloth", _cyl(0.028, 0.030, 0.16, 8), Transform3D(Basis().rotated(Vector3.FORWARD, s * 1.2), Vector3(s * 0.075, HIP_Y + 0.50, 0.0)), "chest")
		_add("flesh", _sph(0.062, 10), _at(Vector3(s * 0.155, HIP_Y + 0.485, 0.0)), "clav_l" if s < 0 else "clav_r")
	# neck and skull: cranium, brow, jaw, a nose, sunken sockets
	_add("flesh", _cyl(0.042, 0.050, 0.11, 8), _at(Vector3(0, HIP_Y + 0.585, 0.0)), "neck")
	_add("flesh", _sph(0.093), Transform3D(Basis().scaled(Vector3(0.98, 1.05, 1.02)), Vector3(0, HIP_Y + 0.685, 0.0)), "head")
	_add("flesh", _bx(0.135, 0.045, 0.135), _at(Vector3(0, HIP_Y + 0.640, 0.012)), "head")     # jaw
	_add("flesh", _bx(0.115, 0.020, 0.040), _at(Vector3(0, HIP_Y + 0.712, 0.075)), "head")     # brow
	_add("flesh", _bx(0.030, 0.045, 0.045), _at(Vector3(0, HIP_Y + 0.680, 0.092)), "head")     # nose
	_add("dark", _sph(0.020, 8), _at(Vector3(-0.036, HIP_Y + 0.688, 0.078)), "head")           # socket
	_add("dark", _sph(0.020, 8), _at(Vector3(0.036, HIP_Y + 0.688, 0.078)), "head")
	_add("dark", _sph(0.088), Transform3D(Basis().scaled(Vector3(1.0, 0.95, 0.75)), Vector3(0, HIP_Y + 0.700, -0.030)), "head")  # hair
	# wound in the chest
	_add("blood", _sph(0.070), Transform3D(Basis().scaled(Vector3(1.1, 1.4, 0.35)), Vector3(0.03, HIP_Y + 0.36, 0.115)), "chest")
	# arms, hands with fingers
	for s in ["l", "r"]:
		var sh: Vector3 = skeleton.get_bone_global_rest(bones["upperarm_" + s]).origin
		var el: Vector3 = skeleton.get_bone_global_rest(bones["forearm_" + s]).origin
		var wr: Vector3 = skeleton.get_bone_global_rest(bones["hand_" + s]).origin
		_add("cloth", _cyl(0.055, 0.042, UPPERARM_L, 10), _at((sh + el) * 0.5), "upperarm_" + s)
		_add("flesh", _sph(0.044, 10), _at(el), "forearm_" + s)
		_add("flesh", _cyl(0.040, 0.028, FOREARM_L, 10), _at((el + wr) * 0.5), "forearm_" + s)
		var side := -1.0 if s == "l" else 1.0
		_add("flesh", _bx(0.055, 0.085, 0.022), _at(wr + Vector3(0, -0.045, 0)), "hand_" + s)   # palm
		for f in 4:
			_add("flesh", _bx(0.011, 0.055, 0.012), _at(wr + Vector3(-0.020 + float(f) * 0.014, -0.115, 0)), "hand_" + s)
		_add("flesh", _bx(0.014, 0.040, 0.014), _at(wr + Vector3(side * 0.035, -0.070, 0.010)), "hand_" + s)  # thumb
		_add("blood", _bx(0.026, FOREARM_L * 0.75, 0.010), _at((el + wr) * 0.5 + Vector3(0, 0, 0.026)), "forearm_" + s)
		# legs
		var th: Vector3 = skeleton.get_bone_global_rest(bones["thigh_" + s]).origin
		var kn: Vector3 = skeleton.get_bone_global_rest(bones["shin_" + s]).origin
		var an: Vector3 = skeleton.get_bone_global_rest(bones["foot_" + s]).origin
		_add("cloth", _cyl(0.078, 0.055, THIGH_L, 10), _at((th + kn) * 0.5), "thigh_" + s)
		_add("flesh", _sph(0.056, 10), _at(kn), "shin_" + s)
		_add("cloth", _cyl(0.052, 0.034, SHIN_L, 10), _at((kn + an) * 0.5), "shin_" + s)
		_add("dark", _bx(0.082, 0.055, 0.215), _at(an + Vector3(0, -0.020, 0.052)), "foot_" + s)

	var mats := {"flesh": flesh, "cloth": cloth, "dark": dark, "blood": blood}
	var out := ArrayMesh.new()
	for key in _groups.keys():
		var g: Dictionary = _groups[key]
		if g["v"].size() == 0:
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["v"]
		arr[Mesh.ARRAY_NORMAL] = g["n"]
		arr[Mesh.ARRAY_TEX_UV] = g["uv"]
		arr[Mesh.ARRAY_BONES] = g["b"]
		arr[Mesh.ARRAY_WEIGHTS] = g["w"]
		arr[Mesh.ARRAY_INDEX] = g["i"]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, mats[key])
	var sk := Skin.new()
	for i in skeleton.get_bone_count():
		sk.add_bind(i, skeleton.get_bone_global_rest(i).affine_inverse())
	var mi := MeshInstance3D.new()
	mi.mesh = out
	mi.skin = sk
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")

func _r(bone: String, e: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bones[bone], Quaternion.from_euler(e))

## face up, sprawled: one arm out, one under, a knee bent, head turned away
func pose_face_up() -> void:
	_r("upperarm_l", Vector3(0.0, 0.0, 1.15))
	_r("upperarm_r", Vector3(-0.35, 0.0, -0.55))
	_r("forearm_l", Vector3(-0.25, 0.0, 0.30))
	_r("forearm_r", Vector3(-0.75, 0.0, -0.20))
	_r("thigh_l", Vector3(0.10, 0.0, 0.16))
	_r("thigh_r", Vector3(-0.55, 0.0, -0.10))
	_r("shin_r", Vector3(1.05, 0.0, 0.0))
	_r("shin_l", Vector3(0.08, 0.0, 0.0))
	_r("head", Vector3(0.05, 0.75, 0.10))
	_r("neck", Vector3(0.06, 0.35, 0.0))
	_r("spine", Vector3(0.0, 0.10, 0.03))

## face down, arms under the chest, legs straight, head turned to one side
func pose_face_down() -> void:
	_r("upperarm_l", Vector3(-0.55, 0.0, 0.95))
	_r("upperarm_r", Vector3(-0.55, 0.0, -0.95))
	_r("forearm_l", Vector3(-1.25, 0.0, 0.10))
	_r("forearm_r", Vector3(-1.25, 0.0, -0.10))
	_r("thigh_l", Vector3(0.04, 0.0, 0.10))
	_r("thigh_r", Vector3(-0.06, 0.0, -0.10))
	_r("shin_l", Vector3(0.18, 0.0, 0.0))
	_r("shin_r", Vector3(0.26, 0.0, 0.0))
	_r("head", Vector3(0.0, 0.95, 0.0))
	_r("neck", Vector3(0.0, 0.35, 0.0))

## on the side, curled: knees drawn up, arms folded in
func pose_curled() -> void:
	_r("hips", Vector3(0.0, 0.0, 0.55))
	_r("thigh_l", Vector3(-1.15, 0.0, 0.10))
	_r("thigh_r", Vector3(-0.95, 0.0, -0.05))
	_r("shin_l", Vector3(1.55, 0.0, 0.0))
	_r("shin_r", Vector3(1.25, 0.0, 0.0))
	_r("upperarm_l", Vector3(-0.75, 0.0, 0.55))
	_r("upperarm_r", Vector3(-0.55, 0.0, -0.65))
	_r("forearm_l", Vector3(-1.35, 0.0, 0.0))
	_r("forearm_r", Vector3(-1.15, 0.0, 0.0))
	_r("spine", Vector3(-0.28, 0.0, 0.10))
	_r("chest", Vector3(-0.18, 0.0, 0.0))
	_r("head", Vector3(0.10, 0.40, 0.0))

func build(kind: String) -> void:
	_build_skeleton()
	_build_mesh()
	match kind:
		"face_up": pose_face_up()
		"face_down": pose_face_down()
		"curled": pose_curled()
