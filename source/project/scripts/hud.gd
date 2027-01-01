extends CanvasLayer
## Everything he touches on a phone: the stick, the torch and NV buttons, the
## cell gauge, and the two screens that are not the world.

signal begin_pressed()
signal torch_pressed()
signal nv_pressed()
signal sprint_changed(on: bool)
signal use_pressed()
signal read_closed()
signal doc_chosen(id: String)
signal bag_opened()
signal gfx_pressed()
signal quality_chosen(i: int)
signal sens_changed(h: float, v: float)
signal volume_changed(v: float)
signal bright_changed(v: float)
signal settings_opened(on: bool)
signal subs_changed(on: bool)

var nv_mul: ColorRect
var nv_add: ColorRect
var cell_label: Label
var cell_fill: ColorRect
var toast_label: Label
var toast_t := 0.0
var title: Control
var dead_panel: Control
var stick: Control
var use_btn: Button
var read_panel: Control
var read_title: Label
var read_body: Label
var bag_panel: Control
var bag_list: VBoxContainer
var bag_btn: Button
var read_paper: ColorRect
var read_close: Button
var prompt_label: String = "TAKE"
var btn_refs := {}
var ui_frames := 0
var laid_out := false
var settings_panel: Control
var settings_card: Control
var q_btns: Array = []
var sl_h: HSlider
var sl_v: HSlider
var sl_vol: HSlider
var sl_bright: HSlider
var gear_btn: Button
var set_close: Button
var perf_label: Label
var set_labels: Array = []
var sub_label: Label
var sub_btn: Button
var subs_on := true
var sub_q: Array = []
var sub_t := 0.0

const SUBT := preload("res://scripts/subtitles.gd")

const NV_SHADER := """
shader_type canvas_item;
// The old build's tube, in the same order: strip the colour, a touch of
// contrast, then tint the luminance green. It keeps the picture's structure, so
// a lit room reads as a lit room instead of a green wash.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float L = dot(c, vec3(0.299, 0.587, 0.114));
	L = clamp((L - 0.5) * 1.12 + 0.5, 0.0, 1.0) * 1.06;
	vec3 tint = vec3(0.34, 1.0, 0.50);
	vec3 outc = tint * L;
	float scan = 0.93 + 0.07 * sin(SCREEN_UV.y * 780.0);
	float d = distance(SCREEN_UV, vec2(0.5, 0.5));
	float vig = mix(0.62, 1.0, smoothstep(0.92, 0.22, d));
	float grain = 0.96 + 0.04 * fract(sin(dot(SCREEN_UV * vec2(917.3, 431.7), vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(outc * scan * vig * grain, 1.0);
}
"""

## The tube does not tint a dark frame, it lifts it: what little light there is
## gets amplified, so the room comes up instead of turning green.
const NV_ADD_SHADER := """
shader_type canvas_item;
render_mode blend_add;
void fragment() {
	vec2 uv = SCREEN_UV;
	float d = distance(uv, vec2(0.5, 0.5));
	float v = smoothstep(0.95, 0.25, d);
	COLOR = vec4(vec3(0.075, 0.185, 0.095) * (0.55 + 0.45 * v), 1.0);
}
"""

const VIG_SHADER := """
shader_type canvas_item;
render_mode blend_mul;
void fragment() {
	vec2 uv = SCREEN_UV;
	float d = distance(uv, vec2(0.5, 0.5));
	float v = smoothstep(0.38, 0.92, d);
	COLOR = vec4(mix(vec3(1.0), vec3(0.22, 0.25, 0.30), v), 1.0);
}
"""

class Stick extends Control:
	var active := false
	var origin := Vector2.ZERO
	var vec := Vector2.ZERO
	const R := 74.0

	func _ready() -> void:
		# purely visual: the HUD tracks the thumb itself, so a drag that leaves
		# this little square keeps steering instead of dying at its edge
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func state(down: bool, o: Vector2, v: Vector2) -> void:
		active = down
		origin = o
		vec = v
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = origin if active else Vector2(size.x * 0.5, size.y * 0.5)
		draw_circle(c, R, Color(0.9, 0.92, 0.9, 0.07))
		draw_arc(c, R, 0.0, TAU, 40, Color(0.85, 0.9, 0.86, 0.22), 2.0)
		draw_circle(c + vec * R, 30.0, Color(0.85, 0.92, 0.88, 0.26))

func _ready() -> void:
	layer = 2
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vsm := ShaderMaterial.new()
	var vsh := Shader.new()
	vsh.code = VIG_SHADER
	vsm.shader = vsh
	vig.material = vsm
	root.add_child(vig)

	nv_mul = ColorRect.new()
	nv_mul.set_anchors_preset(Control.PRESET_FULL_RECT)
	nv_mul.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = NV_SHADER
	sm.shader = sh
	nv_mul.material = sm
	nv_mul.visible = false
	root.add_child(nv_mul)

	nv_add = ColorRect.new()
	nv_add.set_anchors_preset(Control.PRESET_FULL_RECT)
	nv_add.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var am := ShaderMaterial.new()
	var ash := Shader.new()
	ash.code = NV_ADD_SHADER
	am.shader = ash
	nv_add.material = am
	nv_add.visible = false
	root.add_child(nv_add)
	nv_add.mouse_filter = Control.MOUSE_FILTER_IGNORE

	stick = Stick.new()
	stick.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.add_child(stick)

	cell_label = Label.new()
	cell_label.position = Vector2(18, 12)
	cell_label.add_theme_color_override("font_color", Color(0.78, 0.86, 0.80))
	cell_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	cell_label.add_theme_constant_override("shadow_offset_x", 1)
	cell_label.add_theme_constant_override("shadow_offset_y", 1)
	cell_label.text = "CELL 100%"
	root.add_child(cell_label)

	cell_fill = ColorRect.new()
	cell_fill.color = Color(0.62, 0.78, 0.62, 0.9)
	cell_fill.position = Vector2(18, 40)
	cell_fill.size = Vector2(120, 5)
	root.add_child(cell_fill)

	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.position = Vector2(-260, -120)
	toast_label.size = Vector2(520, 40)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84))
	toast_label.modulate.a = 0.0
	root.add_child(toast_label)

	sub_label = Label.new()
	sub_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_label.add_theme_font_size_override("font_size", 15)
	sub_label.add_theme_color_override("font_color", Color(0.90, 0.89, 0.84))
	sub_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	sub_label.add_theme_constant_override("shadow_offset_x", 1)
	sub_label.add_theme_constant_override("shadow_offset_y", 1)
	sub_label.modulate.a = 0.0
	sub_label.visible = false
	root.add_child(sub_label)

	torch_pressed.connect(func(): pass)
	var torch_btn := _mk_button("LIGHT", "light")
	torch_btn.pressed.connect(func(): torch_pressed.emit())
	var nv_btn := _mk_button("NV", "nv")
	nv_btn.pressed.connect(func(): nv_pressed.emit())
	var run_btn := _mk_button("RUN", "run")
	run_btn.button_down.connect(func(): sprint_changed.emit(true))
	run_btn.button_up.connect(func(): sprint_changed.emit(false))
	use_btn = _mk_button("TAKE", "take")
	use_btn.pressed.connect(func(): use_pressed.emit())
	use_btn.visible = false

	var gfx_btn := _mk_button("GFX", "gfx")
	gfx_btn.visible = false
	gfx_btn.pressed.connect(func(): gfx_pressed.emit())
	gear_btn = _mk_button("SET", "gear")
	gear_btn.pressed.connect(open_settings)
	var fs := _mk_button("⛶", "fs")
	fs.pressed.connect(func():
		if OS.has_feature("web"):
			JavaScriptBridge.eval("if(!document.fullscreenElement){document.documentElement.requestFullscreen();}else{document.exitFullscreen();}", true)
		else:
			var m := DisplayServer.window_get_mode()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN))

	# ---- the title card
	title = Control.new()
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(title)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.012, 0.016, 0.62)
	title.add_child(dim)
	var t := Label.new()
	t.text = "THE SILENT WARD"
	t.set_anchors_preset(Control.PRESET_CENTER_TOP)
	t.position = Vector2(-300, 96)
	t.size = Vector2(600, 60)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78))
	title.add_child(t)
	var c := Label.new()
	c.text = "CHAPTER ONE  .  THE OPEN DOOR"
	c.set_anchors_preset(Control.PRESET_CENTER_TOP)
	c.position = Vector2(-300, 152)
	c.size = Vector2(600, 30)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_theme_font_size_override("font_size", 15)
	c.add_theme_color_override("font_color", Color(0.55, 0.55, 0.50))
	title.add_child(c)
	var b := Button.new()
	b.text = "TAP TO BEGIN"
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.flat = true
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(0.80, 0.78, 0.72, 0.85))
	b.pressed.connect(func(): begin_pressed.emit())
	title.add_child(b)

	# ---- death
	dead_panel = Control.new()
	dead_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	dead_panel.visible = false
	root.add_child(dead_panel)
	var dd := ColorRect.new()
	dd.set_anchors_preset(Control.PRESET_FULL_RECT)
	dd.color = Color(0.10, 0.01, 0.01, 0.72)
	dead_panel.add_child(dd)
	var dl := Label.new()
	dl.name = "DeadLabel"
	dl.set_anchors_preset(Control.PRESET_CENTER)
	dl.position = Vector2(-300, -20)
	dl.size = Vector2(600, 40)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.add_theme_font_size_override("font_size", 28)
	dl.add_theme_color_override("font_color", Color(0.85, 0.30, 0.26))
	dl.text = "He found you."
	dead_panel.add_child(dl)

	# ---- a page he is reading
	read_panel = Control.new()
	read_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	read_panel.visible = false
	root.add_child(read_panel)
	var rd := ColorRect.new()
	rd.set_anchors_preset(Control.PRESET_FULL_RECT)
	rd.color = Color(0.02, 0.02, 0.025, 0.88)
	read_panel.add_child(rd)
	read_paper = ColorRect.new()
	var paper_bg := read_paper
	paper_bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	paper_bg.position = Vector2(90, 60)
	paper_bg.size = Vector2(660, 420)
	paper_bg.color = Color(0.72, 0.69, 0.60, 0.97)
	read_panel.add_child(paper_bg)
	read_title = Label.new()
	read_title.position = Vector2(30, 26)
	read_title.size = Vector2(600, 30)
	read_title.add_theme_color_override("font_color", Color(0.10, 0.09, 0.08))
	read_title.add_theme_font_size_override("font_size", 17)
	paper_bg.add_child(read_title)
	read_body = Label.new()
	read_body.position = Vector2(30, 70)
	read_body.size = Vector2(600, 300)
	read_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	read_body.add_theme_color_override("font_color", Color(0.13, 0.12, 0.11))
	read_body.add_theme_font_size_override("font_size", 15)
	paper_bg.add_child(read_body)
	var close_btn := Button.new()
	read_close = close_btn
	close_btn.text = "CLOSE"
	close_btn.position = Vector2(250, 366)
	close_btn.size = Vector2(160, 40)
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.pressed.connect(func(): read_closed.emit())
	paper_bg.add_child(close_btn)

	# ---- the satchel
	bag_btn = Button.new()
	bag_btn.text = "DOCS 0/7"
	bag_btn.position = Vector2(18, 54)
	bag_btn.size = Vector2(120, 32)
	bag_btn.add_theme_font_size_override("font_size", 13)
	bag_btn.add_theme_color_override("font_color", Color(0.78, 0.86, 0.80))
	bag_btn.flat = true
	bag_btn.pressed.connect(func(): bag_opened.emit())
	root.add_child(bag_btn)

	bag_panel = Control.new()
	bag_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bag_panel.visible = false
	root.add_child(bag_panel)
	var bd := ColorRect.new()
	bd.set_anchors_preset(Control.PRESET_FULL_RECT)
	bd.color = Color(0.02, 0.02, 0.025, 0.90)
	bag_panel.add_child(bd)
	var bl := Label.new()
	bl.text = "SATCHEL  .  DOCUMENTS"
	bl.position = Vector2(60, 40)
	bl.add_theme_font_size_override("font_size", 16)
	bl.add_theme_color_override("font_color", Color(0.80, 0.78, 0.70))
	bag_panel.add_child(bl)
	bag_list = VBoxContainer.new()
	bag_list.position = Vector2(60, 84)
	bag_list.size = Vector2(700, 380)
	bag_panel.add_child(bag_list)
	var bclose := Button.new()
	bclose.text = "CLOSE"
	bclose.position = Vector2(60, 470)
	bclose.size = Vector2(160, 40)
	bclose.add_theme_font_size_override("font_size", 15)
	bclose.pressed.connect(func(): bag_panel.visible = false; _world_ui(true))
	bag_panel.add_child(bclose)

	_build_settings(root)


# ---------------------------------------------------------------- settings
## The old build's panel, control for control: graphics preset, look speed
## horizontal and vertical, sound, brightness. No new design.
func _mk_label(parent: Node, text: String, pos: Vector2, sz: Vector2, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _mk_slider(parent: Node, lo: float, hi: float, step: float, val: float) -> HSlider:
	var h := HSlider.new()
	h.min_value = lo
	h.max_value = hi
	h.step = step
	h.value = val
	h.position = Vector2(200, 0)
	h.size = Vector2(330, 24)
	parent.add_child(h)
	return h

func _build_settings(root: Control) -> void:
	settings_panel = Control.new()
	settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_panel.visible = false
	root.add_child(settings_panel)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.012, 0.014, 0.017, 0.93)
	settings_panel.add_child(dim)

	settings_card = Control.new()
	settings_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	settings_card.size = Vector2(560, 320)
	settings_panel.add_child(settings_card)
	var card_bg := ColorRect.new()
	card_bg.name = "CardBg"
	card_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_bg.color = Color(0.045, 0.05, 0.052, 0.94)
	card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_card.add_child(card_bg)

	var head := _mk_label(settings_card, "SETTINGS", Vector2(22, 10), Vector2(300, 30), 20, Color(0.86, 0.84, 0.78))
	var gfx := _mk_label(settings_card, "GRAPHICS", Vector2(22, 52), Vector2(170, 24), 13, Color(0.62, 0.64, 0.60))
	var names := ["LOW", "MEDIUM", "HIGH", "EXTREME"]
	for i in range(names.size()):
		var b := Button.new()
		b.text = names[i]
		b.position = Vector2(200 + i * 86, 48)
		b.size = Vector2(80, 30)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color(0.84, 0.88, 0.84))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.08, 0.08, 0.85)
		sb.border_color = Color(0.45, 0.50, 0.45, 0.45)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var idx := i
		b.pressed.connect(func(): quality_chosen.emit(idx))
		settings_card.add_child(b)
		q_btns.append(b)

	var lh := _mk_label(settings_card, "LOOK SPEED  .  HORIZONTAL", Vector2(22, 92), Vector2(176, 22), 12, Color(0.62, 0.64, 0.60))
	sl_h = _mk_slider(settings_card, 0.3, 2.4, 0.05, 1.0)
	sl_h.position = Vector2(200, 88)
	var lv := _mk_label(settings_card, "LOOK SPEED  .  VERTICAL", Vector2(22, 128), Vector2(176, 22), 12, Color(0.62, 0.64, 0.60))
	sl_v = _mk_slider(settings_card, 0.3, 2.4, 0.05, 1.0)
	sl_v.position = Vector2(200, 124)
	var ls := _mk_label(settings_card, "SOUND", Vector2(22, 164), Vector2(176, 22), 12, Color(0.62, 0.64, 0.60))
	sl_vol = _mk_slider(settings_card, 0.0, 1.0, 0.02, 0.9)
	sl_vol.position = Vector2(200, 160)
	var lb := _mk_label(settings_card, "BRIGHTNESS", Vector2(22, 200), Vector2(176, 22), 12, Color(0.62, 0.64, 0.60))
	sl_bright = _mk_slider(settings_card, 0.8, 2.2, 0.05, 1.0)
	sl_bright.position = Vector2(200, 196)

	sl_h.value_changed.connect(func(_v): sens_changed.emit(float(sl_h.value), float(sl_v.value)))
	sl_v.value_changed.connect(func(_v): sens_changed.emit(float(sl_h.value), float(sl_v.value)))
	sl_vol.value_changed.connect(func(v): volume_changed.emit(float(v)))
	sl_bright.value_changed.connect(func(v): bright_changed.emit(float(v)))

	var lst := _mk_label(settings_card, "SUBTITLES", Vector2(22, 236), Vector2(150, 22), 12, Color(0.62, 0.64, 0.60))
	sub_btn = Button.new()
	sub_btn.text = "ON" if subs_on else "OFF"
	sub_btn.position = Vector2(200, 232)
	sub_btn.size = Vector2(84, 30)
	sub_btn.add_theme_font_size_override("font_size", 12)
	sub_btn.add_theme_color_override("font_color", Color(0.84, 0.88, 0.84))
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.20, 0.32, 0.22, 0.95)
	ssb.border_color = Color(0.55, 0.80, 0.58, 0.9)
	ssb.set_border_width_all(1)
	ssb.set_corner_radius_all(8)
	sub_btn.add_theme_stylebox_override("normal", ssb)
	sub_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	sub_btn.pressed.connect(toggle_subs)
	settings_card.add_child(sub_btn)

	perf_label = _mk_label(settings_card, "FPS --", Vector2(320, 236), Vector2(220, 20), 12, Color(0.55, 0.70, 0.58))

	set_close = Button.new()
	set_close.text = "CLOSE"
	set_close.size = Vector2(150, 38)
	set_close.add_theme_font_size_override("font_size", 14)
	set_close.add_theme_color_override("font_color", Color(0.86, 0.90, 0.86))
	var cb := StyleBoxFlat.new()
	cb.bg_color = Color(0.08, 0.09, 0.09, 0.9)
	cb.border_color = Color(0.5, 0.55, 0.5, 0.45)
	cb.set_border_width_all(1)
	cb.set_corner_radius_all(9)
	set_close.add_theme_stylebox_override("normal", cb)
	set_close.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	set_close.pressed.connect(close_settings)
	settings_card.add_child(set_close)

func _layout_settings(vp: Vector2) -> void:
	if settings_card == null:
		return
	var w: float = minf(560.0, vp.x - 36.0)
	var h: float = minf(320.0, vp.y - 24.0)
	settings_card.size = Vector2(w, h)
	settings_card.position = Vector2((vp.x - w) * 0.5, (vp.y - h) * 0.5)
	if sl_h:
		var sw: float = maxf(120.0, w - 240.0)
		for sl in [sl_h, sl_v, sl_vol, sl_bright]:
			(sl as HSlider).size = Vector2(sw, 24)
	if set_close:
		set_close.position = Vector2(w - 172.0, h - 52.0)

func set_quality_ui(i: int) -> void:
	for k in range(q_btns.size()):
		var b: Button = q_btns[k]
		var on: bool = k == i
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
		sb.bg_color = Color(0.20, 0.32, 0.22, 0.95) if on else Color(0.07, 0.08, 0.08, 0.85)
		sb.border_color = Color(0.55, 0.80, 0.58, 0.9) if on else Color(0.45, 0.50, 0.45, 0.45)
		b.add_theme_stylebox_override("normal", sb)

func set_settings_values(h: float, v: float, vol: float, br: float) -> void:
	if sl_h:
		sl_h.set_value_no_signal(h)
		sl_v.set_value_no_signal(v)
		sl_vol.set_value_no_signal(vol)
		sl_bright.set_value_no_signal(br)

func open_settings() -> void:
	settings_panel.visible = true
	_world_ui(false)
	settings_opened.emit(true)

func close_settings() -> void:
	settings_panel.visible = false
	_world_ui(true)
	settings_opened.emit(false)

func settings_open() -> bool:
	return settings_panel != null and settings_panel.visible

func _mk_button(text: String, key: String) -> Button:
	var b := Button.new()
	b.text = text
	b.set_anchors_preset(Control.PRESET_TOP_LEFT)
	b.size = Vector2(84, 50)
	btn_refs[key] = b
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.07, 0.55)
	sb.border_color = Color(0.55, 0.60, 0.55, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate()
	sb2.bg_color = Color(0.10, 0.13, 0.11, 0.75)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.86))
	b.add_theme_font_size_override("font_size", 15)
	add_child(b)
	return b

## One slot per button, sized from the viewport, so nothing can ever touch.
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 1.0 or vp.y < 1.0:
		return
	var s: float = clampf(min(vp.x / 1163.0, vp.y / 540.0), 0.62, 1.15)
	var w: float = 84.0 * s
	var h: float = 50.0 * s
	var g: float = 10.0 * s
	var m: float = 12.0 * s
	var col: float = vp.x - 2.0 * w - g - m
	_place("light", Vector2(col, vp.y - h - m), Vector2(w, h), s)
	_place("nv", Vector2(col, vp.y - 2.0 * h - 2.0 * g - m), Vector2(w, h), s)
	_place("take", Vector2(col, vp.y - 3.0 * h - 3.0 * g - m), Vector2(w, h), s)
	_place("run", Vector2(vp.x - w - m, vp.y - h - m), Vector2(w, h), s)
	_place("fs", Vector2(vp.x - w - m, m), Vector2(w, h), s)
	_place("gfx", Vector2(vp.x - w - m, m + h + g), Vector2(w, h), s)
	_place("gear", Vector2(vp.x - w - m, m + h + g), Vector2(w, h), s)
	_layout_settings(vp)
	if sub_label:
		var sw: float = minf(660.0, vp.x - 150.0)
		sub_label.size = Vector2(sw, 44)
		sub_label.position = Vector2((vp.x - sw) * 0.5, vp.y - 104.0)
	# the page he is reading has to fit the phone too
	if read_paper:
		var pw: float = minf(660.0, vp.x - 48.0)
		var ph: float = minf(420.0, vp.y - 48.0)
		read_paper.size = Vector2(pw, ph)
		read_paper.position = Vector2((vp.x - pw) * 0.5, (vp.y - ph) * 0.5)
		read_title.position = Vector2(26, 22)
		read_title.size = Vector2(pw - 52, 30)
		read_body.position = Vector2(26, 62)
		read_body.size = Vector2(pw - 52, ph - 132)
		read_close.position = Vector2(pw * 0.5 - 80.0, ph - 56.0)
		read_close.size = Vector2(160, 40)
		var bs: float = clampf(minf(vp.x / 1163.0, vp.y / 540.0), 0.72, 1.0)
		read_body.add_theme_font_size_override("font_size", int(15.0 * bs))
		read_title.add_theme_font_size_override("font_size", int(17.0 * bs))
	if stick:
		var ss: float = clampf(min(vp.y * 0.42, 220.0 * s), 130.0, 240.0)
		(stick as Control).position = Vector2(0.0, vp.y - ss)
		(stick as Control).size = Vector2(ss, ss)
		(stick as Control).custom_minimum_size = Vector2(ss, ss)
		(stick as Control).queue_redraw()

func set_gfx(n: String) -> void:
	var b: Button = btn_refs.get("gfx")
	if b:
		b.text = "GFX " + n

func _place(key: String, pos: Vector2, sz: Vector2, s: float) -> void:
	var b: Button = btn_refs.get(key)
	if b == null:
		return
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", int(clampf(15.0 * s, 10.0, 17.0)))

func _dump_ui() -> void:
	if not OS.has_feature("web"):
		return
	var parts := PackedStringArray()
	for k in btn_refs.keys():
		var r: Rect2 = (btn_refs[k] as Control).get_global_rect()
		parts.append('"%s":[%.0f,%.0f,%.0f,%.0f]' % [k, r.position.x, r.position.y, r.size.x, r.size.y])
	for k in range(q_btns.size()):
		var qr: Rect2 = (q_btns[k] as Control).get_global_rect()
		parts.append('"q%d":[%.0f,%.0f,%.0f,%.0f]' % [k, qr.position.x, qr.position.y, qr.size.x, qr.size.y])
	var sl_names := ["slh", "slv", "slvol", "slbr"]
	var sl_list := [sl_h, sl_v, sl_vol, sl_bright]
	for i in range(sl_list.size()):
		if sl_list[i] != null:
			var rr: Rect2 = (sl_list[i] as Control).get_global_rect()
			parts.append('"%s":[%.0f,%.0f,%.0f,%.0f]' % [sl_names[i], rr.position.x, rr.position.y, rr.size.x, rr.size.y])
	if sub_btn != null:
		var sr2: Rect2 = sub_btn.get_global_rect()
		parts.append('"subs":[%.0f,%.0f,%.0f,%.0f]' % [sr2.position.x, sr2.position.y, sr2.size.x, sr2.size.y])
	if set_close != null:
		var cr: Rect2 = set_close.get_global_rect()
		parts.append('"close":[%.0f,%.0f,%.0f,%.0f]' % [cr.position.x, cr.position.y, cr.size.x, cr.size.y])
	var sr: Rect2 = (stick as Control).get_global_rect()
	parts.append('"stick":[%.0f,%.0f,%.0f,%.0f]' % [sr.position.x, sr.position.y, sr.size.x, sr.size.y])
	var vp := get_viewport().get_visible_rect().size
	parts.append('"vp":[%.0f,%.0f]' % [vp.x, vp.y])
	JavaScriptBridge.eval("window.__swUi={%s};" % ",".join(parts), true)

func _ready_layout() -> void:
	_layout()
	get_viewport().size_changed.connect(_layout)

func _process(delta: float) -> void:
	if not laid_out:
		laid_out = true
		_ready_layout()
	ui_frames += 1
	if ui_frames % 30 == 0:
		_dump_ui()
	if settings_panel != null and settings_panel.visible and perf_label != null:
		perf_label.text = "FPS %d   DRAWS %d   TRIS %dk" % [
			Engine.get_frames_per_second(),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)]
	if sub_q.size() > 0:
		sub_t -= delta
		if sub_t <= 0.0:
			sub_q.pop_front()
			if sub_q.size() > 0:
				_show_sub(sub_q[0])
			else:
				sub_label.text = ""
	if sub_label != null:
		var hidden: bool = (read_panel != null and read_panel.visible) or (dead_panel != null and dead_panel.visible) or (settings_panel != null and settings_panel.visible)
		sub_label.visible = sub_q.size() > 0 and not hidden
		if sub_label.visible and sub_q.size() > 0:
			sub_label.modulate.a = clampf(minf(sub_t, 0.45) / 0.45, 0.0, 1.0)
	if toast_t > 0.0:
		toast_t -= delta
		toast_label.modulate.a = clampf(toast_t, 0.0, 1.0)
	if stick and stick is Stick:
		var s: Stick = stick
		if s.vec != Vector2.ZERO:
			s.queue_redraw()

func set_battery(v: float) -> void:
	cell_label.text = "CELL %d%%" % int(round(v * 100.0))
	cell_fill.size.x = 120.0 * clampf(v, 0.0, 1.0)
	cell_fill.color = Color(0.62, 0.78, 0.62, 0.9) if v > 0.25 else Color(0.85, 0.45, 0.25, 0.95)

func set_nv(on: bool) -> void:
	nv_mul.visible = on
	nv_add.visible = false

## One caption from the table. Anything not in the table is not captioned, so a
## footstep or a heartbeat never fills the band.
func sound_cue(kind: String) -> void:
	var line: String = SUBT.line(kind)
	if line != "":
		say(line)

func say(text: String, secs := 3.2) -> void:
	if not subs_on or text == "":
		return
	sub_q.append({"text": text, "t": secs})
	if sub_q.size() == 1:
		_show_sub(sub_q[0])

func _show_sub(e: Dictionary) -> void:
	sub_t = float(e["t"])
	sub_label.text = String(e["text"])
	sub_label.modulate.a = 1.0

func toggle_subs() -> void:
	set_subs(not subs_on)
	subs_changed.emit(subs_on)

## Setting the switch without the signal, for loading a saved preference.
func set_subs(on: bool) -> void:
	subs_on = on
	if sub_btn != null:
		sub_btn.text = "ON" if subs_on else "OFF"
		var sb: StyleBoxFlat = sub_btn.get_theme_stylebox("normal").duplicate()
		sb.bg_color = Color(0.20, 0.32, 0.22, 0.95) if subs_on else Color(0.07, 0.08, 0.08, 0.85)
		sb.border_color = Color(0.55, 0.80, 0.58, 0.9) if subs_on else Color(0.45, 0.50, 0.45, 0.45)
		sub_btn.add_theme_stylebox_override("normal", sb)
	if not subs_on and sub_label != null:
		sub_q.clear()
		sub_label.text = ""
		sub_label.visible = false

func subtitle_text() -> String:
	return sub_label.text if sub_label != null else ""

func toast(text: String, secs := 2.2) -> void:
	toast_label.text = text
	toast_t = secs
	toast_label.modulate.a = 1.0

func show_title(on: bool) -> void:
	title.visible = on

func show_dead(on: bool, text := "He found you.") -> void:
	dead_panel.visible = on
	if on:
		var l := dead_panel.get_node_or_null("DeadLabel")
		if l:
			l.text = text

func set_prompt(text: String) -> void:
	prompt_label = text
	if use_btn:
		use_btn.text = text

func _world_ui(on: bool) -> void:
	for k in btn_refs.keys():
		if k == "gfx":
			continue
		(btn_refs[k] as Control).visible = on
	if stick:
		(stick as Control).visible = on
	cell_label.visible = on
	cell_fill.visible = on
	if bag_btn:
		bag_btn.visible = on

func show_doc(t: String, b: String) -> void:
	read_title.text = t
	read_body.text = b
	read_panel.visible = true
	_world_ui(false)

func hide_doc() -> void:
	read_panel.visible = false
	_world_ui(true)

func reading() -> bool:
	return read_panel != null and read_panel.visible

func bag_open() -> bool:
	return bag_panel != null and bag_panel.visible

func show_bag(entries: Array) -> void:
	for c in bag_list.get_children():
		c.queue_free()
	if entries.is_empty():
		var l := Label.new()
		l.text = "Nothing in it yet."
		l.add_theme_color_override("font_color", Color(0.62, 0.60, 0.55))
		bag_list.add_child(l)
	for e in entries:
		var b := Button.new()
		b.text = e["title"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.82, 0.80, 0.72))
		var id: String = e["id"]
		b.pressed.connect(func(): doc_chosen.emit(id))
		bag_list.add_child(b)
	bag_panel.visible = true
	_world_ui(false)

func set_doc_count(n: int, total: int) -> void:
	if bag_btn:
		bag_btn.text = "DOCS %d/%d" % [n, total]

func show_use(on: bool) -> void:
	if use_btn:
		use_btn.visible = on

## ---- touch, tracked by finger index -------------------------------------
## One finger on the left half is the stick, any other finger is the look. Both
## are handled here rather than by the stick Control, so neither one has to be
## lifted for the other to work, and a thumb that slides out of the stick's
## square keeps steering.
var stick_index := -1
var look_index := -1
var look_prev := Vector2.ZERO
var look_acc := Vector2.ZERO
var stick_down := false
var stick_origin := Vector2.ZERO
var stick_vec := Vector2.ZERO
const STICK_R := 74.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			if stick_index == -1 and p.x < get_viewport().get_visible_rect().size.x * 0.5:
				stick_index = event.index
				stick_down = true
				stick_origin = p
				stick_vec = Vector2.ZERO
			elif look_index == -1:
				look_index = event.index
				look_prev = p
		else:
			if event.index == stick_index:
				stick_index = -1
				stick_down = false
				stick_vec = Vector2.ZERO
			if event.index == look_index:
				look_index = -1
		_sync_stick()
	elif event is InputEventScreenDrag:
		if event.index == stick_index:
			var d: Vector2 = (event.position - stick_origin) / STICK_R
			if d.length() > 1.0:
				d = d.normalized()
			stick_vec = d
			_sync_stick()
		elif event.index == look_index:
			look_acc += event.position - look_prev
			look_prev = event.position

func _sync_stick() -> void:
	if stick and stick is Stick:
		var c: Control = stick
		(c as Stick).state(stick_down, stick_origin - c.position, stick_vec)

func take_look() -> Vector2:
	var v := look_acc
	look_acc = Vector2.ZERO
	return v

func stick_vector() -> Vector2:
	return stick_vec
