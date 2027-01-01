extends GPUParticles3D
## Dust in the beam. It only exists inside the cone, so it only catches the
## torch when the torch is on and pointing at it.

func _ready() -> void:
	amount = 30
	lifetime = 9.0
	preprocess = 3.0
	explosiveness = 0.0
	randomness = 0.8
	fixed_fps = 0
	local_coords = false
	visibility_aabb = AABB(Vector3(-6, -6, -10), Vector3(12, 12, 14))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.45, 0.45, 1.1)
	pm.direction = Vector3(0, 0, -1)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.004
	pm.initial_velocity_max = 0.022
	pm.gravity = Vector3(0.002, 0.004, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	pm.color = Color(0.62, 0.56, 0.46, 0.55)
	process_material = pm

	var quad := SphereMesh.new()
	quad.radius = 0.0042
	quad.height = 0.0084
	quad.radial_segments = 6
	quad.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.62, 0.56, 0.46, 0.45)
	m.disable_receive_shadows = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = m
	draw_pass_1 = quad
	position = Vector3(0, 0, -3.0)

func _process(_d: float) -> void:
	var t := get_parent()
	if t is Node3D:
		visible = (t as Node3D).visible and (t as Node3D).is_visible_in_tree()
