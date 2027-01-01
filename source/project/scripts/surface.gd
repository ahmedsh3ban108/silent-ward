extends Node
## The look pass. Real CC0 photo surfaces (Poly Haven, 1K) on the geometry that is
## already there, applied triplanar so no UV work is needed, plus normal and
## roughness maps so the torch has relief to catch. The three families with no
## photo surface (bed linen, paper, carton) still get a generated map so nothing
## in the level is a flat colour.
##
## Maps live in res://tex as <slug>_diff.jpg, <slug>_nor_gl.jpg, <slug>_rough.jpg.

const S := 128
const RS := 64

var tex := {}
var cache := {}
var applied := 0

# slug: Poly Haven texture set ("" = generate), scale: metres per repeat,
# tint: how far the photo is pulled down into this building's gloom,
# bump: normal strength, kind: generator used when slug is empty
const FAM := {
	"wall":  {"slug": "painted_plaster_wall", "scale": 2.0, "tint": Color(0.30, 0.30, 0.29), "bump": 1.0, "kind": "plaster"},
	"wain":  {"slug": "painted_plaster_wall", "scale": 1.3, "tint": Color(0.20, 0.235, 0.21), "bump": 0.8, "kind": ""},
	"floor": {"slug": "concrete_floor_worn_001", "scale": 3.0, "tint": Color(0.16, 0.16, 0.155), "bump": 1.0, "kind": ""},
	"ceil":  {"slug": "painted_concrete", "scale": 2.6, "tint": Color(0.105, 0.110, 0.115), "bump": 0.7, "kind": ""},
	"trim":  {"slug": "painted_concrete", "scale": 1.2, "tint": Color(0.17, 0.18, 0.17), "bump": 1.0, "kind": ""},
	"desk":  {"slug": "painted_concrete", "scale": 1.1, "tint": Color(0.20, 0.21, 0.20), "bump": 1.0, "kind": ""},
	"metal": {"slug": "rusty_metal_02", "scale": 1.0, "tint": Color(0.18, 0.17, 0.15), "bump": 1.0, "kind": ""},
	"wood":  {"slug": "old_planks_02", "scale": 1.2, "tint": Color(0.34, 0.31, 0.26), "bump": 1.0, "kind": ""},
	"door":  {"slug": "painted_concrete", "scale": 1.1, "tint": Color(0.22, 0.23, 0.21), "bump": 1.0, "kind": ""},
	"tile":  {"slug": "dirty_tiles", "scale": 1.6, "tint": Color(0.13, 0.14, 0.13), "bump": 1.0, "kind": ""},
	"dark":  {"slug": "painted_concrete", "scale": 2.2, "tint": Color(0.05, 0.05, 0.06), "bump": 1.0, "kind": ""},
	"sheet": {"slug": "", "scale": 1.6, "tint": Color(1, 1, 1), "bump": 1.4, "kind": "cloth"},
	"paper": {"slug": "", "scale": 0.35, "tint": Color(1, 1, 1), "bump": 0.6, "kind": "paper"},
	"carton": {"slug": "", "scale": 0.6, "tint": Color(1, 1, 1), "bump": 1.4, "kind": "paper"},
}
const BASE := {
	"sheet": Color(0.190, 0.185, 0.165),
	"paper": Color(0.340, 0.330, 0.280),
	"carton": Color(0.200, 0.160, 0.110),
}
# the deep end of the wing is worse than the front: damaged plaster back there
const WALL_FAR := {"slug": "damaged_plaster", "scale": 2.2, "tint": Color(0.28, 0.28, 0.27), "bump": 1.0, "kind": ""}

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	build()
	apply()
	dust()
	await get_tree().create_timer(1.4).timeout
	apply()

func build() -> void:
	for k in FAM.keys():
		var d: Dictionary = FAM[k]
		if String(d["slug"]) != "":
			continue
		tex[k] = _family(k, String(d["kind"]), BASE[k])
	print("[SW] surfaces: ", tex.size(), " generated, photos for the rest")

func _maps(slug: String) -> Dictionary:
	if cache.has(slug):
		return cache[slug]
	var t := {"albedo": null, "normal": null, "rough": null}
	var a := "res://tex/%s_diff.jpg" % slug
	if ResourceLoader.exists(a):
		t["albedo"] = load(a)
	var n := "res://tex/%s_nor_gl.jpg" % slug
	if ResourceLoader.exists(n):
		t["normal"] = load(n)
	var r := "res://tex/%s_rough.jpg" % slug
	if ResourceLoader.exists(r):
		t["rough"] = load(r)
	cache[slug] = t
	return t

# ---------------------------------------------------------------- apply
func apply() -> void:
	var root: Node = get_tree().root
	var seen := {}
	applied = 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.material_override == null:
			continue
		var m := mi.material_override as StandardMaterial3D
		if m == null:
			continue
		var key: String = m.resource_name
		if not FAM.has(key) or seen.has(m):
			continue
		seen[m] = true
		var d: Dictionary = FAM[key]
		if key == "wall" and mi.global_transform.origin.z < -9.0:
			d = WALL_FAR
		var slug := String(d["slug"])
		var t: Dictionary
		if slug == "":
			t = tex[key]
			m.albedo_color = Color(0.115, 0.108, 0.098) if key == "sheet" else Color(1, 1, 1)
		else:
			t = _maps(slug)
			m.albedo_color = d["tint"]
		if t.get("albedo") != null:
			m.albedo_texture = t["albedo"]
		if t.get("normal") != null:
			m.normal_enabled = true
			m.normal_texture = t["normal"]
			m.normal_scale = float(d["bump"])
		if t.get("rough") != null:
			m.roughness_texture = t["rough"]
			m.roughness = 1.0
		m.metallic = 0.0
		m.metallic_specular = 0.35
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * (1.0 / maxf(float(d["scale"]), 0.05))
		applied += 1
	print("[SW] surfaces applied to ", applied, " materials")

# ---------------------------------------------------------------- generated families
func _family(key: String, kind: String, base: Color) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) & 0x7fffffff
	var mid := FastNoiseLite.new()
	mid.seed = int(rng.randi())
	mid.frequency = 0.045
	mid.fractal_octaves = 4
	var fine := FastNoiseLite.new()
	fine.seed = int(rng.randi())
	fine.frequency = 0.30
	fine.fractal_octaves = 2
	var hgt := PackedFloat32Array()
	hgt.resize(S * S)
	var alb := PackedByteArray()
	alb.resize(S * S * 3)
	var rgh := PackedByteArray()
	rgh.resize(RS * RS)
	for y in S:
		var u := float(y) / float(S)
		for x in S:
			var v := float(x) / float(S)
			var m2 := mid.get_noise_2d(x, y) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var h := 0.5
			var shade := 1.0
			var rough := 0.95
			if kind == "cloth":
				var weave := (sin(v * PI * 10.0) * 0.5 + 0.5) * (sin(u * PI * 10.0) * 0.5 + 0.5)
				h = 0.35 + weave * 0.45 + (f - 0.5) * 0.25
				shade = 0.90 + weave * 0.08 + m2 * 0.06
				rough = 0.97
			else:
				h = 0.5 + (f - 0.5) * 0.7
				shade = 0.88 + f * 0.14 + m2 * 0.06
				rough = 0.95
			hgt[y * S + x] = h
			var o := (y * S + x) * 3
			alb[o] = int(clampf(base.r * shade, 0.0, 1.0) * 255.0)
			alb[o + 1] = int(clampf(base.g * shade, 0.0, 1.0) * 255.0)
			alb[o + 2] = int(clampf(base.b * shade, 0.0, 1.0) * 255.0)
			if x % 2 == 0 and y % 2 == 0:
				rgh[(y / 2) * RS + (x / 2)] = int(clampf(rough, 0.0, 1.0) * 255.0)
	var t := {}
	t["albedo"] = ImageTexture.create_from_image(Image.create_from_data(S, S, false, Image.FORMAT_RGB8, alb))
	t["normal"] = _normal(hgt, 1.6)
	t["rough"] = ImageTexture.create_from_image(Image.create_from_data(RS, RS, false, Image.FORMAT_L8, rgh))
	return t

func _normal(hgt: PackedFloat32Array, strength: float) -> ImageTexture:
	var buf := PackedByteArray()
	buf.resize(S * S * 3)
	var k := strength * 6.0
	for y in S:
		var yu := (y - 1 + S) % S
		var yd := (y + 1) % S
		for x in S:
			var xl := (x - 1 + S) % S
			var xr := (x + 1) % S
			var nx := (hgt[y * S + xl] - hgt[y * S + xr]) * k
			var ny := (hgt[yu * S + x] - hgt[yd * S + x]) * k
			var inv := 1.0 / sqrt(nx * nx + ny * ny + 1.0)
			var o := (y * S + x) * 3
			buf[o] = int((nx * inv * 0.5 + 0.5) * 255.0)
			buf[o + 1] = int((ny * inv * 0.5 + 0.5) * 255.0)
			buf[o + 2] = int((inv * 0.5 + 0.5) * 255.0)
	return ImageTexture.create_from_image(Image.create_from_data(S, S, false, Image.FORMAT_RGB8, buf))

# ---------------------------------------------------------------- air
func _mote() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var dd := Vector2(float(x) - 15.5, float(y) - 15.5).length() / 15.5
			var a: float = clampf(1.0 - dd, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * 0.9))
	return ImageTexture.create_from_image(img)

func dust() -> void:
	if get_node_or_null("Dust") != null:
		return
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.amount = 220
	p.lifetime = 16.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(10.0, 1.7, 19.0)
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3(0, -0.010, 0)
	p.initial_velocity_min = 0.015
	p.initial_velocity_max = 0.085
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.7
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _mote()
	mat.albedo_color = Color(0.82, 0.86, 0.90, 0.42)
	q.material = mat
	p.mesh = q
	p.position = Vector3(0.0, 1.4, -7.0)
	add_child(p)
	print("[SW] dust: ", p.amount, " motes")
