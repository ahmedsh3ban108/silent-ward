extends Node3D
## Everything the ward is covered in, and how bad it is, in one file.
##
## Two rules here. Nothing is placed at random: a pool sits where the floor is
## lowest, a cone comes off an impact point and thins with distance, a drag runs
## from a bed to a doorway and narrows as it goes, a climb starts at the floor
## and works up the wall. And the whole intensity is INTENSITY.

const INTENSITY := 1.0
const BLOOD := Color(0.048, 0.005, 0.006)

# ---- surfaces first: a massacre site is filthy before it is bloody
const GRIME_ON := ["wall", "floor", "ceil", "wain", "trim", "sheet", "paper", "door"]

var tex := {}
var blood_mat := {}

var TS := 1.0
var grime_mats: Array = []
var rough_tex: ImageTexture = null

func _ready() -> void:
	TS = Q.tex_scale()
	tex["grime"] = _grime()
	tex["pool"] = _pool(11)
	tex["pool_big"] = _pool(23)
	tex["cone"] = _cone(31)
	tex["drag"] = _drag(47)
	tex["climb"] = _climb(53)
	tex["mist"] = _mist(67)
	tex["hand"] = _hand()
	_grime_surfaces()
	_build_blood()
	_build_message()

## The texture half of the graphics preset. Called again when he changes it.
func rebuild_textures() -> void:
	TS = Q.tex_scale()
	tex["pool"] = _pool(11)
	tex["pool_big"] = _pool(23)
	tex["cone"] = _cone(31)
	tex["drag"] = _drag(47)
	for k in blood_mat.keys():
		(blood_mat[k] as StandardMaterial3D).albedo_texture = tex[k]
	if rough_tex != null:
		for k in blood_mat.keys():
			if k == "pool" or k == "pool_big":
				(blood_mat[k] as StandardMaterial3D).roughness_texture = rough_tex
	for m in grime_mats:
		(m as StandardMaterial3D).albedo_texture = tex["grime"]

# ---------------------------------------------------------------- filth
func _grime_surfaces() -> void:
	var level := get_parent().get_node_or_null("Level")
	if level == null:
		return
	var seen := {}
	for n in level.get_children():
		var mi := n as MeshInstance3D
		if mi == null or mi.material_override == null:
			continue
		var m := mi.material_override as StandardMaterial3D
		if m == null or seen.has(m):
			continue
		seen[m] = true
		if not GRIME_ON.has(m.resource_name):
			continue
		m.albedo_texture = tex["grime"]
		grime_mats.append(m)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.42, 0.42, 0.42)
		var dark := 0.18
		if m.resource_name == "sheet":
			dark = 0.44
		elif m.resource_name == "wain" or m.resource_name == "trim":
			dark = 0.34
		m.albedo_color = m.albedo_color.darkened(dark)
		m.roughness = minf(1.0, m.roughness + 0.06)

func _grime() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for y in range(256):
		for x in range(256):
			img.set_pixel(x, y, Color(0.62, 0.62, 0.60, 1.0))
	# mottled damp
	for i in range(150):
		var cx := rng.randf() * 256.0
		var cy := rng.randf() * 256.0
		var r := 8.0 + rng.randf() * 46.0
		var a := 0.05 + rng.randf() * 0.16
		_blobc(img, cx, cy, r, Color(0.30, 0.28, 0.26, a))
	# vertical runs of dirt
	for i in range(90):
		var x := rng.randf() * 256.0
		var y := rng.randf() * 200.0
		var len := 20.0 + rng.randf() * 90.0
		var steps := int(len)
		for k in range(steps):
			_blobc(img, x + sin(float(k) * 0.3) * 1.4, y + float(k), 2.4, Color(0.26, 0.24, 0.22, 0.10))
	# scuffs
	for i in range(26):
		var x := rng.randf() * 256.0
		var y := rng.randf() * 256.0
		var a := rng.randf() * TAU
		var len := 10.0 + rng.randf() * 34.0
		for k in range(int(len)):
			_blobc(img, x + cos(a) * k, y + sin(a) * k, 1.6, Color(0.85, 0.85, 0.82, 0.10))
	return ImageTexture.create_from_image(img)

func _blobc(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	var x0: int = maxi(0, int(cx - r))
	var x1: int = mini(img.get_width() - 1, int(cx + r))
	var y0: int = maxi(0, int(cy - r))
	var y1: int = mini(img.get_height() - 1, int(cy + r))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var d := sqrt(dx * dx + dy * dy)
			if d > r:
				continue
			var f: float = 1.0 - (d / maxf(r, 0.001))
			var src: Color = img.get_pixel(x, y)
			img.set_pixel(x, y, src.lerp(c, clampf(f * 1.6, 0.0, 1.0) * c.a * 4.0))

func _drop(img: Image, cx: float, cy: float, r: float, a: float) -> void:
	_blobc(img, cx, cy, r, Color(BLOOD.r, BLOOD.g, BLOOD.b, a))

# ---------------------------------------------------------------- the marks themselves
## A pool: a solid body with a ragged edge, darker where it has dried at the
## rim, with a few satellites thrown clear and tendrils running out of it.
func _pool(seed_val: int) -> ImageTexture:
	var W := int(224.0 * TS)
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	var rough := Image.create(W, W, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	rough.fill(Color(1, 1, 1, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var c := float(W) * 0.5
	var R := float(W) * 0.44
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var prof := PackedFloat32Array()
	prof.resize(360)
	for i in range(360):
		var th := float(i) / 360.0 * TAU
		# a puddle, not a firework: near round, with the edge only slightly
		# irregular. Big radial swings read as a starburst from above.
		var r := 0.885 + 0.055 * sin(2.0 * th + 0.7) + 0.040 * sin(3.0 * th + 2.1) \
			+ 0.030 * sin(5.0 * th + 4.4) + 0.018 * sin(9.0 * th + 1.3) \
			+ 0.010 * sin(15.0 * th + 5.1)
		prof[i] = clampf(r + rng.randf_range(-0.010, 0.010), 0.70, 0.985)
	for y in range(W):
		for x in range(W):
			var dx := float(x) - c
			var dy := float(y) - c
			var d := sqrt(dx * dx + dy * dy)
			if d > R + 6.0:
				continue
			var idx := int((atan2(dy, dx) + PI) / TAU * 360.0) % 360
			var lim: float = prof[idx] * R
			var a := 1.0
			if d > lim:
				a = clampf((lim + 4.0 - d) / 4.0, 0.0, 1.0)
			if a <= 0.0:
				continue
			var t: float = d / maxf(lim, 1.0)
			# one smooth body, darker where it dried at the rim; no fine pattern
			var shade: float = lerpf(1.06, 0.72, smoothstep(0.35, 1.0, t))
			shade *= 0.95 + 0.05 * sin(dx * 0.031 + ph1) * sin(dy * 0.028 + ph2)
			img.set_pixel(x, y, Color(BLOOD.r * shade, BLOOD.g * shade, BLOOD.b * shade, a))
			# wet in the middle, dry and matte where it thinned out
			var rg: float = lerpf(0.16, 0.92, smoothstep(0.45, 1.0, t))
			rough.set_pixel(x, y, Color(rg, rg, rg, 1.0))
	# thrown clear of the body
	# thrown clear of the body, and kept inside the texture: anything past the
	# edge is cut by the quad and shows as a straight line on the floor
	for i in range(70):
		var a2 := rng.randf() * TAU
		var rad2 := R * (1.01 + pow(rng.randf(), 1.6) * 0.06)
		_drop(img, c + cos(a2) * rad2, c + sin(a2) * rad2, 0.7 + rng.randf() * 1.6, 0.5)
	# a few short runs out of the edge, not a starburst
	for i in range(3):
		var a3 := rng.randf() * TAU
		var l := 5.0 + rng.randf() * 6.0
		for k in range(int(l)):
			_drop(img, c + cos(a3) * (R * 0.94 + k), c + sin(a3) * (R * 0.94 + k),
				maxf(0.5, 1.4 - float(k) * 0.12), 0.40)
	var tex := ImageTexture.create_from_image(img)
	rough_tex = ImageTexture.create_from_image(rough)
	return tex

## A cone: an impact point at the left edge, a solid fan close in, mist far out.
func _cone(seed_val: int) -> ImageTexture:
	var W := int(256.0 * TS)
	var Hh := int(128.0 * TS)
	var img := Image.create(W, Hh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var cy := float(Hh) * 0.5
	for x in range(W):
		var t := float(x) / float(W)
		var spread: float = lerpf(float(Hh) * 0.07, float(Hh) * 0.44, pow(t, 0.7))
		for y in range(Hh):
			var d: float = absf(float(y) - cy)
			if d > spread:
				continue
			var al: float = (1.0 - pow(d / maxf(spread, 1.0), 1.6)) * lerpf(1.0, 0.30, pow(t, 1.2))
			if al <= 0.02:
				continue
			var shade: float = lerpf(1.22, 0.66, t) * (0.93 + 0.07 * sin(t * 4.1 + float(y) * 0.02))
			img.set_pixel(x, y, Color(BLOOD.r * shade, BLOOD.g * shade, BLOOD.b * shade, clampf(al, 0.0, 1.0)))
	for i in range(320):
		var t2 := rng.randf()
		var spread2: float = lerpf(float(Hh) * 0.07, float(Hh) * 0.46, pow(t2, 0.7))
		_drop(img, 6.0 + t2 * (float(W) - 12.0), cy + rng.randf_range(-spread2, spread2) * 1.1,
			0.5 + rng.randf() * 1.4, 0.6)
	return ImageTexture.create_from_image(img)

## A drag: a solid smear, wide and heavy at the head, narrowing to a single
## line at the tail, with the edges breaking up into droplets.
func _drag(seed_val: int) -> ImageTexture:
	var W := int(256.0 * TS)
	var Hh := int(96.0 * TS)
	var img := Image.create(W, Hh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for x in range(W):
		var t := float(x) / float(W)
		var half: float = lerpf(float(Hh) * 0.44, float(Hh) * 0.11, pow(t, 0.55))
		var cy: float = float(Hh) * 0.5 + sin(t * 7.0) * 2.2
		for y in range(Hh):
			var d: float = absf(float(y) - cy)
			var al := 0.0
			if d < half:
				al = 1.0
			elif d < half + 3.0:
				al = (half + 3.0 - d) / 3.0
			if al <= 0.0:
				continue
			var shade: float = lerpf(1.16, 0.64, t) * (0.92 + 0.08 * sin(t * 5.3 + float(y) * 0.012))
			img.set_pixel(x, y, Color(BLOOD.r * shade, BLOOD.g * shade, BLOOD.b * shade, al))
	for i in range(200):
		var t2 := rng.randf()
		var half2: float = lerpf(float(Hh) * 0.44, float(Hh) * 0.11, pow(t2, 0.55))
		var cy2: float = float(Hh) * 0.5 + sin(t2 * 7.0) * 2.2
		var side: float = 1.0 if rng.randf() < 0.5 else -1.0
		_drop(img, t2 * float(W), cy2 + side * (half2 + rng.randf() * 6.0), 0.8 + rng.randf() * 2.0, 0.75)
	return ImageTexture.create_from_image(img)

## A climb: dense at the floor, thinning as it goes up, with runs coming back down.
func _climb(seed_val: int) -> ImageTexture:
	var W := 256
	var Hh := 512
	var img := Image.create(W, Hh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var cx := float(W) * 0.5
	for i in range(900):
		var t := pow(rng.randf(), 1.7)
		var y := float(Hh) - 10.0 - t * (float(Hh) - 24.0)
		var x := cx + rng.randf_range(-float(W) * 0.40, float(W) * 0.40) * (1.0 - t * 0.5)
		_drop(img, x, y, maxf(0.6, 4.5 * (1.0 - t) + 0.6), 0.45)
	for i in range(500):
		var t2 := rng.randf()
		var y2 := float(Hh) - 10.0 - t2 * (float(Hh) - 20.0)
		_drop(img, cx + rng.randf_range(-float(W) * 0.44, float(W) * 0.44), y2, 0.5 + rng.randf() * 1.1, 0.40)
	for i in range(18):
		var x3 := cx + rng.randf_range(-float(W) * 0.34, float(W) * 0.34)
		var y3 := float(Hh) - 20.0 - rng.randf() * 300.0
		var l := 24.0 + rng.randf() * 110.0
		for k in range(int(l)):
			_drop(img, x3 + sin(float(k) * 0.4) * 0.7, y3 + float(k), 1.2, 0.40)
	return ImageTexture.create_from_image(img)

func _mist(seed_val: int) -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in range(1400):
		_drop(img, rng.randf() * 256.0, rng.randf() * 256.0, 0.5 + rng.randf() * 1.3, 0.55)
	return ImageTexture.create_from_image(img)

func _hand() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_drop(img, 32, 40, 13, 0.85)
	for i in range(5):
		_drop(img, 18.0 + i * 7.0, 16.0 + absf(2.0 - i) * 4.0, 3.6, 0.85)
	_drop(img, 32, 54, 8, 0.7)
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- where it all is, and why
# p: position. s: size in metres. rot: in-plane turn. face: which way it lies.
# Everything below is caused by something: a pool sits at a low point or under a
# bed, a cone comes off an impact on a wall, a drag runs from a bed to a doorway
# and narrows, a climb starts at the floor and works up.
const MARKS := [
	# ---- reception: the trail comes in from the doors and heads for the corridor
	{"p": Vector3(-2.6, 0.014, -0.75), "s": Vector2(3.6, 1.05), "rot": 1.62, "face": "up", "t": "drag", "a": 0.62},
	{"p": Vector3(0.6, 0.014, -0.55), "s": Vector2(3.1, 0.95), "rot": 1.44, "face": "up", "t": "drag", "a": 0.55},
	{"p": Vector3(3.4, 0.014, -0.9), "s": Vector2(3.3, 0.90), "rot": 1.70, "face": "up", "t": "drag", "a": 0.48},
	{"p": Vector3(-8.5, 0.014, 6.6), "s": Vector2(2.8, 2.6), "rot": 0.0, "face": "up", "t": "pool", "a": 0.90},
	{"p": Vector3(8.3, 0.014, -1.1), "s": Vector2(2.2, 1.8), "rot": 0.4, "face": "up", "t": "pool", "a": 0.80},
	{"p": Vector3(-9.76, 0.85, -4.2), "s": Vector2(2.6, 1.3), "rot": 0.0, "face": "px", "t": "cone", "a": 0.75},
	{"p": Vector3(-3.4, 1.02, -1.06), "s": Vector2(0.5, 0.5), "rot": 0.0, "face": "pz", "t": "hand", "a": 0.85},
	{"p": Vector3(-4.1, 0.55, -1.06), "s": Vector2(0.46, 0.46), "rot": 0.2, "face": "pz", "t": "hand", "a": 0.70},
	{"p": Vector3(-3.2, 0.90, -7.78), "s": Vector2(1.7, 2.8), "rot": 0.0, "face": "pz", "t": "climb", "a": 0.80},
	{"p": Vector3(5.2, 0.014, 3.0), "s": Vector2(1.8, 1.8), "rot": 1.1, "face": "up", "t": "mist", "a": 0.55},

	# ---- the corridor: heavier, and it gets worse going north
	{"p": Vector3(0.0, 0.014, -20.4), "s": Vector2(3.2, 2.6), "rot": 0.0, "face": "up", "t": "pool_big", "a": 0.95},
	{"p": Vector3(-0.6, 0.014, -12.4), "s": Vector2(4.6, 1.2), "rot": -1.05, "face": "up", "t": "drag", "a": 0.90},
	{"p": Vector3(-1.45, 0.014, -14.9), "s": Vector2(1.5, 1.3), "rot": 0.0, "face": "up", "t": "pool", "a": 0.90},
	{"p": Vector3(1.45, 0.014, -18.4), "s": Vector2(1.4, 1.2), "rot": 0.0, "face": "up", "t": "pool", "a": 0.90},
	{"p": Vector3(-1.56, 1.05, -10.6), "s": Vector2(2.2, 3.4), "rot": 0.0, "face": "px", "t": "climb", "a": 0.70},
	{"p": Vector3(1.56, 1.05, -11.4), "s": Vector2(2.2, 3.2), "rot": 0.0, "face": "nx", "t": "climb", "a": 0.85},
	{"p": Vector3(-1.56, 1.10, -20.6), "s": Vector2(2.6, 3.6), "rot": 0.0, "face": "px", "t": "climb", "a": 0.95},
	{"p": Vector3(1.56, 1.10, -21.2), "s": Vector2(2.2, 3.0), "rot": 0.0, "face": "nx", "t": "climb", "a": 0.90},
	{"p": Vector3(1.56, 1.55, -8.9), "s": Vector2(2.2, 1.2), "rot": 0.0, "face": "nx", "t": "cone", "a": 0.85},
	{"p": Vector3(-1.56, 0.55, -13.1), "s": Vector2(0.5, 0.5), "rot": 0.0, "face": "px", "t": "hand", "a": 0.85},
	{"p": Vector3(-1.56, 0.52, -13.9), "s": Vector2(0.5, 0.5), "rot": 0.3, "face": "px", "t": "hand", "a": 0.90},
	{"p": Vector3(1.56, 0.55, -19.2), "s": Vector2(0.5, 0.5), "rot": 0.0, "face": "nx", "t": "hand", "a": 0.95},
	{"p": Vector3(0.3, 4.17, -14.0), "s": Vector2(3.4, 2.2), "rot": 0.0, "face": "down", "t": "pool_big", "a": 0.85},
	{"p": Vector3(-0.6, 4.17, -19.0), "s": Vector2(2.6, 2.0), "rot": 1.0, "face": "down", "t": "pool", "a": 0.75},
	{"p": Vector3(0.0, 0.014, -10.2), "s": Vector2(2.4, 2.4), "rot": 0.7, "face": "up", "t": "mist", "a": 0.60},

	# ---- ward 13: the worst of it, and it fills the floor between the beds
	{"p": Vector3(-6.4, 0.014, -14.6), "s": Vector2(4.6, 3.8), "rot": 0.2, "face": "up", "t": "pool_big", "a": 0.95},
	{"p": Vector3(-7.6, 0.014, -13.2), "s": Vector2(2.9, 2.3), "rot": 0.0, "face": "up", "t": "pool_big", "a": 0.95},
	{"p": Vector3(-7.6, 0.014, -16.0), "s": Vector2(3.3, 2.7), "rot": 0.8, "face": "up", "t": "pool_big", "a": 0.95},
	{"p": Vector3(-4.8, 0.014, -15.1), "s": Vector2(6.2, 1.5), "rot": -1.30, "face": "up", "t": "drag", "a": 0.95},
	{"p": Vector3(-7.6, 0.695, -13.1), "s": Vector2(1.2, 1.0), "rot": 0.4, "face": "up", "t": "pool", "a": 0.95},
	{"p": Vector3(-7.6, 0.695, -15.8), "s": Vector2(1.4, 1.2), "rot": 1.3, "face": "up", "t": "pool", "a": 0.95},
	{"p": Vector3(-8.76, 1.00, -14.5), "s": Vector2(2.8, 3.6), "rot": 0.0, "face": "px", "t": "climb", "a": 0.95},
	{"p": Vector3(-5.4, 1.00, -11.22), "s": Vector2(2.6, 3.2), "rot": 0.0, "face": "pz", "t": "climb", "a": 0.90},
	{"p": Vector3(-8.76, 1.60, -16.6), "s": Vector2(2.4, 1.4), "rot": 0.0, "face": "px", "t": "cone", "a": 0.85},
	{"p": Vector3(-8.76, 0.55, -13.4), "s": Vector2(0.52, 0.52), "rot": 0.0, "face": "px", "t": "hand", "a": 0.95},
	{"p": Vector3(-8.76, 0.52, -15.4), "s": Vector2(0.52, 0.52), "rot": 0.2, "face": "px", "t": "hand", "a": 0.90},
	{"p": Vector3(-2.0, 0.55, -14.2), "s": Vector2(0.5, 0.5), "rot": 0.0, "face": "nx", "t": "hand", "a": 0.90},
	{"p": Vector3(-5.0, 4.17, -14.0), "s": Vector2(3.0, 2.2), "rot": 0.0, "face": "down", "t": "pool", "a": 0.80},
	{"p": Vector3(-4.0, 0.014, -12.4), "s": Vector2(2.2, 2.2), "rot": 0.9, "face": "up", "t": "mist", "a": 0.65},

	# ---- records office: the room it started in
	{"p": Vector3(4.6, 0.014, -19.4), "s": Vector2(4.2, 3.4), "rot": 0.6, "face": "up", "t": "pool_big", "a": 0.95},
	{"p": Vector3(3.0, 0.014, -17.4), "s": Vector2(3.6, 1.3), "rot": -1.2, "face": "up", "t": "drag", "a": 0.90},
	{"p": Vector3(8.74, 1.10, -17.3), "s": Vector2(2.6, 3.4), "rot": 0.0, "face": "nx", "t": "climb", "a": 0.95},
	{"p": Vector3(5.4, 1.10, -15.22), "s": Vector2(2.8, 3.2), "rot": 0.0, "face": "pz", "t": "climb", "a": 0.90},
	{"p": Vector3(8.74, 1.50, -20.2), "s": Vector2(2.2, 1.3), "rot": 0.0, "face": "nx", "t": "cone", "a": 0.85},
	{"p": Vector3(8.74, 0.55, -18.6), "s": Vector2(0.55, 0.55), "rot": 0.0, "face": "nx", "t": "hand", "a": 0.95},
	{"p": Vector3(6.0, 4.17, -18.0), "s": Vector2(2.8, 2.2), "rot": 0.4, "face": "down", "t": "pool", "a": 0.80},
	{"p": Vector3(2.6, 0.014, -19.8), "s": Vector2(2.4, 2.4), "rot": 0.3, "face": "up", "t": "mist", "a": 0.60},
]

func _build_blood() -> void:
	for k in tex.keys():
		if k == "grime":
			continue
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex[k]
		m.albedo_color = Color(1, 1, 1, 1)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		if (k == "pool" or k == "pool_big") and rough_tex != null:
			m.roughness_texture = rough_tex
		blood_mat[k] = m
	var n_up := 0
	var n_dn := 0
	var n_px := 0
	var n_nx := 0
	var n_pz := 0
	var n_nz := 0
	for d in MARKS:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = d["s"]
		mi.mesh = q
		var base: StandardMaterial3D = blood_mat[d["t"]]
		var mm: StandardMaterial3D = base.duplicate()
		mm.albedo_color = Color(1, 1, 1, clampf(float(d["a"]) * INTENSITY, 0.0, 1.0))
		mi.material_override = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p: Vector3 = d["p"]
		# every decal gets its own plane. Coplanar transparent quads at the same
		# height fight for depth and come out as regular stripes.
		match d["face"]:
			"up":
				n_up += 1
				p.y += float(n_up) * 0.0045
			"down":
				n_dn += 1
				p.y -= float(n_dn) * 0.0045
			"px":
				n_px += 1
				p.x -= 0.132 + float(n_px) * 0.0035
			"nx":
				n_nx += 1
				p.x += 0.132 + float(n_nx) * 0.0035
			"pz":
				n_pz += 1
				p.z -= float(n_pz) * 0.0035
			_:
				n_nz += 1
				p.z += float(n_nz) * 0.0035
		mi.position = p
		var r: float = d["rot"]
		match d["face"]:
			"up":
				mi.rotation = Vector3(-PI / 2.0, 0.0, r)
			"down":
				mi.rotation = Vector3(PI / 2.0, 0.0, r)
			"px":
				mi.rotation = Vector3(0.0, PI / 2.0, r)
			"nx":
				mi.rotation = Vector3(0.0, -PI / 2.0, r)
			"pz":
				mi.rotation = Vector3(0.0, 0.0, r)
			_:
				mi.rotation = Vector3(0.0, PI, r)
		add_child(mi)

# ---------------------------------------------------------------- the wall message
# His wording, exactly: I FOUND YOU AND I KILL YOU. Strokes, not a font, with a
# clear margin round the letters so nothing crosses them.
const MESSAGE := "I FOUND YOU AND I KILL YOU"
const MSG_LINES := ["I FOUND YOU", "AND I KILL YOU"]

const STROKES := {
	"I": [[Vector2(0.5, 0.0), Vector2(0.5, 1.0)]],
	"F": [[Vector2(0.15, 1.0), Vector2(0.15, 0.0)], [Vector2(0.15, 0.0), Vector2(0.75, 0.0)], [Vector2(0.15, 0.48), Vector2(0.62, 0.48)]],
	"O": [[Vector2(0.5, 0.0), Vector2(0.18, 0.16), Vector2(0.05, 0.5), Vector2(0.18, 0.84), Vector2(0.5, 1.0), Vector2(0.82, 0.84), Vector2(0.95, 0.5), Vector2(0.82, 0.16), Vector2(0.5, 0.0)]],
	"U": [[Vector2(0.12, 0.0), Vector2(0.12, 0.72), Vector2(0.28, 0.95), Vector2(0.5, 1.0), Vector2(0.72, 0.95), Vector2(0.88, 0.72), Vector2(0.88, 0.0)]],
	"N": [[Vector2(0.12, 1.0), Vector2(0.12, 0.0)], [Vector2(0.12, 0.05), Vector2(0.82, 0.95)], [Vector2(0.82, 1.0), Vector2(0.82, 0.0)]],
	"D": [[Vector2(0.12, 0.0), Vector2(0.12, 1.0)], [Vector2(0.12, 0.0), Vector2(0.55, 0.04), Vector2(0.85, 0.3), Vector2(0.88, 0.62), Vector2(0.6, 0.94), Vector2(0.12, 1.0)]],
	"Y": [[Vector2(0.08, 0.0), Vector2(0.5, 0.52)], [Vector2(0.92, 0.0), Vector2(0.5, 0.52)], [Vector2(0.5, 0.52), Vector2(0.5, 1.0)]],
	"A": [[Vector2(0.05, 1.0), Vector2(0.5, 0.0), Vector2(0.95, 1.0)], [Vector2(0.24, 0.62), Vector2(0.76, 0.62)]],
	"K": [[Vector2(0.12, 0.0), Vector2(0.12, 1.0)], [Vector2(0.88, 0.0), Vector2(0.12, 0.55)], [Vector2(0.35, 0.44), Vector2(0.9, 1.0)]],
	"L": [[Vector2(0.15, 0.0), Vector2(0.15, 1.0), Vector2(0.8, 1.0)]],
}

func _build_message() -> void:
	var W := 1024
	var Hh := 320
	var img := Image.create(W, Hh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var margin := 34.0
	var cell: float = (float(W) - margin * 2.0) / 15.2
	var lh: float = cell * 1.45
	var gap: float = lh * 0.36
	var y0: float = (float(Hh) - (lh * 2.0 + gap)) * 0.5
	for li in range(MSG_LINES.size()):
		var top: float = y0 + float(li) * (lh + gap)
		var line: String = MSG_LINES[li]
		var x: float = margin + (15.2 - float(line.length()) - 0.6) * 0.5 * cell
		for ch in line:
			if ch == " ":
				x += cell * 0.52
				continue
			if not STROKES.has(ch):
				x += cell
				continue
			for stroke in STROKES[ch]:
				var prev: Vector2 = Vector2(-1.0, -1.0)
				for pt in stroke:
					var q := Vector2(x + float(pt.x) * cell * 0.86 + rng.randf_range(-1.4, 1.4),
						top + float(pt.y) * lh + rng.randf_range(-1.6, 1.6))
					if prev.x >= 0.0:
						_msg_line(img, prev, q, rng)
					prev = q
			# blood runs down from the bottom of the letters, never across them
			if rng.randf() < 0.55:
				var dx: float = x + rng.randf_range(0.15, 0.75) * cell
				var room: float = float(Hh) - margin - (top + lh)
				var l: float = minf(rng.randf_range(6.0, 34.0), room)
				if li == 0:
					l = minf(l, gap * 0.55)
				if l > 4.0:
					_msg_drip(img, dx, top + lh, l)
			x += cell * 1.02
	var tex2 := ImageTexture.create_from_image(img)
	var mi := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(3.3, 3.3 * float(Hh) / float(W))
	mi.mesh = q2
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex2
	m.albedo_color = Color(1, 1, 1, clampf(0.98 * INTENSITY, 0.0, 1.0))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.metallic_specular = 0.0
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(-1.688, 1.78, -17.45)
	mi.rotation = Vector3(0.0, PI / 2.0, 0.0)
	add_child(mi)

## One stroke of a finger dragged through blood: solid down its length, wide in
## the middle, tapering at both ends, its edges ragged and its ends blotchy.
func _msg_line(img: Image, a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> void:
	var len := a.distance_to(b)
	if len < 0.5:
		_drop(img, a.x, a.y, 4.0, 1.0)
		return
	var dir := (b - a) / len
	var nrm := Vector2(-dir.y, dir.x)
	var w0: float = 3.2 + rng.randf() * 1.6
	var wm: float = 6.4 + rng.randf() * 2.6
	var wob: float = rng.randf() * TAU
	var steps: int = maxi(2, int(len))
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var taper: float = sin(pow(t, 0.72) * PI)
		var w: float = lerpf(w0, wm, taper)
		var off: float = sin(t * 9.0 + wob) * 0.9 + sin(t * 23.0 + wob * 2.0) * 0.5
		var p: Vector2 = a + dir * float(i) + nrm * off
		_drop(img, p.x, p.y, w, 1.0)
	var notches: int = int(len / 6.0) + 2
	for i in range(notches):
		var t2 := rng.randf()
		var p2: Vector2 = a + dir * (t2 * len)
		var side: float = 1.0 if rng.randf() < 0.5 else -1.0
		var w2: float = lerpf(w0, wm, sin(pow(t2, 0.72) * PI))
		img.set_pixel(clampi(int(p2.x + nrm.x * side * w2 * 0.9), 0, img.get_width() - 1),
			clampi(int(p2.y + nrm.y * side * w2 * 0.9), 0, img.get_height() - 1), Color(0, 0, 0, 0))
	for i in range(int(len / 5.0) + 1):
		var t3 := rng.randf()
		var p3: Vector2 = a + dir * (t3 * len) + nrm * rng.randf_range(-1.0, 1.0) * (wm + 2.0)
		_drop(img, p3.x, p3.y, 0.7 + rng.randf() * 1.6, 0.85)

func _msg_drip(img: Image, x: float, y: float, length: float) -> void:
	var steps := int(length)
	for i in range(steps):
		var t := float(i) / maxf(float(steps), 1.0)
		var w: float = lerpf(2.6, 0.7, t)
		_drop(img, x + sin(float(i) * 0.3) * 0.9, y + float(i), w, 0.95)
	_drop(img, x, y + length, 2.4, 0.95)

## A pool of blood under something that was placed by hand: same texture, same
## material and same off-plane trick as every other mark, so a corpse pool is not
## a second system.
func add_pool(pos: Vector3, size: float, alpha := 0.9, rot := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 0.78)
	mi.mesh = q
	var base: StandardMaterial3D = blood_mat["pool_big"] if size > 1.1 else blood_mat["pool"]
	var mm: StandardMaterial3D = base.duplicate()
	mm.albedo_color = Color(1, 1, 1, clampf(alpha * INTENSITY, 0.0, 1.0))
	mi.material_override = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0.0, 0.006, 0.0)
	mi.rotation = Vector3(-PI / 2.0, 0.0, rot)
	add_child(mi)
