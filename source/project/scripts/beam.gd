extends MeshInstance3D
## The torch beam, as a mesh. The renderer we ship on cannot do volumetric fog,
## so the shaft of light in the air is a cone: additive, depth tested so it
## never draws through a wall, brightest just in front of the lens and gone
## before the far end, warm and slightly dirty rather than white.

const LEN := 7.2
const ANGLE_DEG := 23.0

func _ready() -> void:
	var tan_a := tan(deg_to_rad(ANGLE_DEG))
	# t along the beam, and how strong the air glows there
	var rings := [
		[0.00, 0.00],
		[0.04, 0.30],
		[0.10, 0.62],
		[0.20, 0.55],
		[0.36, 0.34],
		[0.58, 0.17],
		[0.80, 0.06],
		[1.00, 0.00],
	]
	var seg := 20
	var pts := []
	for r in rings:
		var t: float = r[0]
		var a: float = r[1]
		var row := []
		var rad: float = tan_a * t * LEN * 0.94
		for i in seg:
			var ang := TAU * float(i) / float(seg)
			row.append({"p": Vector3(cos(ang) * rad, sin(ang) * rad, -t * LEN), "a": a})
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.52, 0.47, 0.39)
	# two cones: a tight faint core and a wider, fainter halo, so the edge of
	# the beam is not a line you can trace
	for pass_i in [[0.90, 0.055], [1.28, 0.022]]:
		var rscale: float = pass_i[0]
		var ascale: float = pass_i[1]
		for j in rings.size() - 1:
			for i in seg:
				var i2 := (i + 1) % seg
				var quad := [pts[j][i], pts[j][i2], pts[j + 1][i], pts[j + 1][i2]]
				var tri := [[0, 1, 2], [1, 3, 2]]
				for t3 in tri:
					for k in t3:
						var q: Dictionary = quad[k]
						var p: Vector3 = q["p"]
						st.set_color(Color(col.r, col.g, col.b, float(q["a"]) * ascale))
						st.add_vertex(Vector3(p.x * rscale, p.y * rscale, p.z))
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.no_depth_test = false
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 1)
	m.disable_receive_shadows = true
	self.mesh = mesh
	self.material_override = m
	self.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	self.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

var _t := 0.0

func _process(d: float) -> void:
	var t := get_parent()
	if t is Node3D:
		visible = (t as Node3D).visible
	# breathe very slightly, out of step with the torch flicker
	_t += d
	if material_override is StandardMaterial3D:
		var m: StandardMaterial3D = material_override
		m.albedo_color = Color(1, 1, 1, 0.92 + 0.08 * sin(_t * 1.7))
