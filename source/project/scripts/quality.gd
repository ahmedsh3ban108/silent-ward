extends Node
## What the graphics preset actually buys him. Three levers, and all three are
## the things that cost a phone frames: how many lights are live, whether
## anything casts a shadow, and how big the blood textures are. The static room
## geometry is merged per material either way, so the draw calls are already down
## before a preset touches anything.

const NAMES := ["LOW", "MED", "HIGH", "MAX"]

var preset := 1
var lights: Array = []
var player: Node3D = null
var merged := false
var stat_meshes_before := 0
var stat_meshes_after := 0
var _acc := 0.0

func tex_scale() -> float:
	return 0.55 if preset == 0 else (1.25 if preset >= 3 else 1.0)

func shadows_on() -> bool:
	return preset >= 2

func light_budget() -> int:
	match preset:
		0:
			return 3
		1:
			return 10
		_:
			return 999

func setup(level: Node3D, lights_node: Node3D, p: Node3D) -> void:
	player = p
	if lights_node != null:
		lights = lights_node.get_children()
	call_deferred("_merge", level)
	call_deferred("apply")

## One mesh per material per room instead of one node per box. The collision
## shapes are siblings of the meshes, so they stay exactly where they were.
func _merge(level: Node3D) -> void:
	if level == null or merged:
		return
	var groups := {}
	var kill: Array = []
	for n in level.get_children():
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var m := mi.material_override as StandardMaterial3D
		if m == null:
			continue
		var room := _room(mi.position)
		var k: String = m.resource_name + "|" + room
		var g: Dictionary = groups.get(k, {})
		if g.is_empty():
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			g = {"st": st, "mat": m}
			groups[k] = g
		(g["st"] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		kill.append(mi)
	stat_meshes_before = kill.size()
	for mi in kill:
		mi.free()
	for k in groups.keys():
		var g: Dictionary = groups[k]
		var mesh: ArrayMesh = (g["st"] as SurfaceTool).commit()
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.name = "M_" + k.replace("|", "_")
		mi.material_override = g["mat"]
		level.add_child(mi)
		stat_meshes_after += 1
	merged = true
	print("[SW] merged ", stat_meshes_before, " meshes into ", stat_meshes_after, " draw calls")

func _room(p: Vector3) -> String:
	if p.x < -1.9:
		return "ward"
	if p.x > 1.9:
		return "records"
	if p.z < -7.6:
		return "corridor"
	return "reception"

func apply() -> void:
	var torch: SpotLight3D = null
	if player != null:
		torch = player.get_node_or_null("Head/Camera3D/Torch")
	if torch != null:
		torch.shadow_enabled = shadows_on()
	for l in lights:
		var lt := l as OmniLight3D
		if lt != null:
			lt.shadow_enabled = false
			lt.visible = true
	if preset >= 2 and lights.size() > 0 and player != null:
		var best: OmniLight3D = null
		var bd := 1e9
		for l in lights:
			var lt := l as OmniLight3D
			if lt == null:
				continue
			var d: float = lt.global_position.distance_squared_to(player.global_position)
			if d < bd:
				bd = d
				best = lt
		if best != null:
			best.shadow_enabled = true
	_cull()

func _process(delta: float) -> void:
	if light_budget() >= lights.size():
		return
	_acc += delta
	if _acc < 0.35:
		return
	_acc = 0.0
	_cull()

func _cull() -> void:
	if player == null or lights.is_empty():
		return
	var n := light_budget()
	if n >= lights.size():
		for l in lights:
			l.visible = true
		return
	# his own room first, then whatever else is close: a preset must never
	# black out the room he is standing in.
	var mine := _room(player.global_position)
	var arr: Array = []
	for l in lights:
		var lt := l as Node3D
		if lt == null:
			continue
		var far: int = 0 if _room(lt.global_position) == mine else 1
		arr.append([far, lt.global_position.distance_squared_to(player.global_position), lt])
	arr.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for i in range(arr.size()):
		var lt: Node3D = arr[i][2]
		var on: bool = i < n
		if lt.visible != on:
			lt.visible = on
			if on and preset >= 2 and i == 0:
				(lt as OmniLight3D).shadow_enabled = true

func set_preset(i: int) -> void:
	preset = clampi(i, 0, NAMES.size() - 1)
	apply()

func cycle() -> int:
	set_preset((preset + 1) % NAMES.size())
	return preset
