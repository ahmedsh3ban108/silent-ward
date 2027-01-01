extends Node
## CC0 props (Poly Haven, glTF, textures downscaled to 512). Each one is measured
## on load, scaled to a real-world length, tinted down into this building's gloom
## and placed from the table below, so the level itself stays text.

const LIST := [
	{"slug": "wheelchair_01", "pos": Vector3(-1.15, 0, -15.7), "yaw": 0.9, "len": 1.05, "lift": 0.0, "tint": 0.55, "rough": 0.10},
	{"slug": "painted_wooden_cabinet", "pos": Vector3(-3.2, 0, -17.55), "yaw": 0.0, "len": 0.92, "lift": 0.0, "tint": 0.55, "rough": 0.05},
	{"slug": "medical_box", "pos": Vector3(-6.55, 0, -12.55), "yaw": 0.35, "len": 0.26, "lift": 0.628, "tint": 0.20, "rough": 0.25},
	{"slug": "steel_frame_shelves_01", "pos": Vector3(8.45, 0, -18.2), "yaw": 1.5708, "h": 1.95, "lift": 0.0, "tint": 0.62, "rough": 0.05},
	{"slug": "steel_frame_shelves_01", "pos": Vector3(8.45, 0, -20.3), "yaw": 1.5708, "h": 1.95, "lift": 0.0, "tint": 0.62, "rough": 0.05},
	{"slug": "metal_office_desk", "pos": Vector3(4.6, 0, -19.4), "yaw": 0.2, "len": 1.7, "lift": 0.0, "tint": 0.58, "rough": 0.05},
	{"slug": "CashRegister_01", "pos": Vector3(-2.25, 0, -1.5), "yaw": 0.0, "len": 0.42, "lift": 0.98, "tint": 0.45, "rough": 0.0},
	{"slug": "WetFloorSign_01", "pos": Vector3(0.85, 0, -9.3), "yaw": 0.7, "len": 0.55, "lift": 0.0, "tint": 0.90, "rough": 0.0},
	{"slug": "mounted_fluorescent_lights", "pos": Vector3(0, 0, -9.8), "yaw": 0.0, "len": 1.45, "top": 4.18, "tint": 0.90, "rough": 0.0},
	{"slug": "mounted_fluorescent_lights", "pos": Vector3(0, 0, -13.6), "yaw": 0.0, "len": 1.45, "top": 4.18, "tint": 0.90, "rough": 0.0},
	{"slug": "mounted_fluorescent_lights", "pos": Vector3(0, 0, -17.4), "yaw": 0.0, "len": 1.45, "top": 4.18, "tint": 0.90, "rough": 0.0},
	{"slug": "mounted_fluorescent_lights", "pos": Vector3(0, 0, -20.8), "yaw": 0.0, "len": 1.45, "top": 4.18, "tint": 0.90, "rough": 0.0},
]

var placed := 0
var tinted := {}

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	place()

func _bounds(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box

func _tint(n: Node, tint: float, rough: float) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mats: Array = []
		if mi.material_override != null:
			mats.append(mi.material_override)
		else:
			for i in mi.mesh.get_surface_count():
				var m = mi.mesh.surface_get_material(i)
				if m != null:
					mats.append(m)
		for m in mats:
			var sm := m as StandardMaterial3D
			if sm == null or tinted.has(sm):
				continue
			tinted[sm] = true
			sm.albedo_color = Color(sm.albedo_color.r * tint, sm.albedo_color.g * tint, sm.albedo_color.b * tint)
			sm.roughness = clampf(sm.roughness + rough, 0.0, 1.0)
			sm.metallic_specular = 0.3
			if sm.emission_enabled:
				sm.emission_energy_multiplier = sm.emission_energy_multiplier * 0.55

func place() -> void:
	for d in LIST:
		var slug: String = d["slug"]
		var path := "res://props/%s/%s.gltf" % [slug, slug]
		if not ResourceLoader.exists(path):
			print("[SW] prop missing: ", path)
			continue
		var scn: PackedScene = load(path)
		var inst: Node3D = scn.instantiate()
		add_child(inst)
		await get_tree().process_frame
		var box := _bounds(inst)
		var size := box.size
		var longest: float = maxf(size.x, size.z)
		var s: float
		if d.has("h"):
			s = float(d["h"]) / maxf(size.y, 0.001)
		else:
			s = float(d["len"]) / maxf(longest, 0.001)
		inst.scale = Vector3(s, s, s)
		_tint(inst, float(d.get("tint", 1.0)), float(d.get("rough", 0.0)))
		var centre := box.get_center()
		var y: float
		if d.has("top"):
			y = float(d["top"]) - (box.position.y + box.size.y) * s
		else:
			y = float(d.get("lift", 0.0)) - box.position.y * s
		inst.position = Vector3(float(d["pos"].x) - centre.x * s, y, float(d["pos"].z) - centre.z * s)
		inst.rotation.y = float(d["yaw"])
		placed += 1
		print("[SW] prop ", slug, " native ", size, " scale ", snappedf(s, 0.001))
	print("[SW] props placed: ", placed)
