extends Node
## Wires Adam, the Orderly, the doors, the paper and the HUD together.

@onready var main: Node3D = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")
@onready var hud: CanvasLayer = main.get_node("HUD")
@onready var orderly: Node3D = main.get_node("Orderly")
@onready var world_env: WorldEnvironment = main.get_node("WorldEnvironment")

var doors: Node3D
var docs: Node3D
var gore: Node3D
var surf: Node
var props: Node
var corpses: Node
var nurse: Node
var sfx: Node
var cp: Node
var playing := false
var dead := false
## Chapter one has no hunter. The Orderly is never active here: he cannot path,
## cannot hear, cannot catch and cannot kill. What is left of him is his sound,
## and a few sightings placed far enough away that they can never reach you.
const CHAPTER := 1
## His rule: she does not appear at any time of her own. Every appearance is a
## placement he authors. These three are authored placements kept on file, and they
## stay OFF until he gives the times. Nothing here is random, ever.
const SIGHTINGS_ON := false
var sightings_done := {}
var sighting_t := 0.0
const SIGHTINGS := [
	{"tz": -5.6, "tr": 3.2, "fx": 0.0, "fz": -20.4, "hold": 2.4, "cue": "monstep", "vol": -3.0},
	{"tz": -12.6, "tr": 2.8, "fx": -1.9, "fz": -15.4, "hold": 1.7, "cue": "creak", "vol": -4.0},
	{"tz": -17.6, "tr": 2.8, "fx": 1.9, "fz": -19.2, "hold": 1.6, "cue": "monstep", "vol": -2.0},
]
var frames := 0
var base_ambient := 0.115
var debug_joy := Vector2.ZERO
var joy_cb: JavaScriptObject
var look_cb: JavaScriptObject
var yaw_cb: JavaScriptObject
var tp_cb_ref: JavaScriptObject
var ord_cb_ref: JavaScriptObject
var nurse_cb: JavaScriptObject
var calm_cb: JavaScriptObject
var pitch_cb: JavaScriptObject
var rec_start_cb: JavaScriptObject
var rec_end_cb: JavaScriptObject
var say_cb: JavaScriptObject
var dump_cb: JavaScriptObject
var kill_cb: JavaScriptObject
var motes_cb: JavaScriptObject
var has_key := false
var vol := 0.9
var bright := 1.0
var drawer_searched := false
var pause := false
var DOC_TOTAL := 7
const DRAWER := Vector3(-3.4, 0.55, -1.05)

func _ready() -> void:
	print("[SW] ready. engine=", Engine.get_version_info().string, " web=", OS.has_feature("web"))
	base_ambient = world_env.environment.ambient_light_energy
	_sky()
	doors = preload("res://scripts/doors.gd").new()
	doors.name = "Doors"
	main.add_child.call_deferred(doors)
	docs = preload("res://scripts/docs.gd").new()
	docs.name = "Docs"
	main.add_child.call_deferred(docs)
	docs.doc_taken.connect(_on_doc_taken)
	Q.setup(main.get_node("Level"), main.get_node_or_null("Lights"), player)
	gore = preload("res://scripts/gore.gd").new()
	gore.name = "Gore"
	main.add_child.call_deferred(gore)
	surf = preload("res://scripts/surface.gd").new()
	surf.name = "Surface"
	main.add_child.call_deferred(surf)
	props = preload("res://scripts/props.gd").new()
	props.name = "Props"
	main.add_child.call_deferred(props)
	nurse = preload("res://scripts/nurse.gd").new()
	nurse.name = "Nurse"
	nurse.position = Vector3(-1.72, 0.0, -14.52)
	nurse.rotation.y = 1.5708
	nurse.speed = 0.0
	main.add_child.call_deferred(nurse)
	corpses = preload("res://scripts/corpses.gd").new()
	corpses.name = "Corpses"
	corpses.gore = gore
	main.add_child.call_deferred(corpses)
	cp = preload("res://scripts/checkpoint.gd").new()
	cp.name = "Checkpoint"
	cp.bind(self)
	main.add_child.call_deferred(cp)
	sfx = preload("res://scripts/audio.gd").new()
	sfx.name = "Audio"
	main.add_child.call_deferred(sfx)
	sfx.cue.connect(hud.sound_cue)
	hud.set_gfx(Q.NAMES[Q.preset])
	hud.gfx_pressed.connect(func():
		var i: int = Q.cycle()
		hud.set_gfx(Q.NAMES[i])
		gore.rebuild_textures()
		hud.toast("Graphics: " + Q.NAMES[i], 1.6))
	hud.quality_chosen.connect(func(i: int):
		Q.set_preset(i)
		hud.set_quality_ui(i)
		hud.set_gfx(Q.NAMES[i])
		if gore != null:
			gore.rebuild_textures()
		write_settings()
		hud.toast("Graphics: " + Q.NAMES[i], 1.4))
	hud.sens_changed.connect(func(h: float, v: float):
		player.sens_h = h
		player.sens_v = v
		write_settings())
	hud.volume_changed.connect(func(v: float):
		vol = v
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
		write_settings())
	hud.subs_changed.connect(func(on: bool): write_settings())
	hud.bright_changed.connect(func(v: float):
		bright = v
		_apply_bright()
		write_settings())
	hud.settings_opened.connect(func(on: bool):
		player.ui_block = on
		pause = on)
	hud.begin_pressed.connect(_begin)
	hud.torch_pressed.connect(player.toggle_torch)
	hud.nv_pressed.connect(player.toggle_nv)
	hud.use_pressed.connect(_use)
	hud.sprint_changed.connect(func(on: bool): player.sprinting = on)
	hud.read_closed.connect(_close_doc)
	hud.doc_chosen.connect(_open_doc)
	hud.bag_opened.connect(_open_bag)
	player.battery_changed.connect(hud.set_battery)
	player.torch_changed.connect(func(on: bool): hud.toast("Torch on." if on else "Torch off.", 1.2))
	player.nv_changed.connect(_on_nv)
	player.toast.connect(hud.toast)
	orderly.caught.connect(_on_caught)
	player.set_look(false)
	var saved: Dictionary = cp.read()
	if not saved.is_empty():
		cp.cp = saved.get("cp", {})
		has_key = bool(saved.get("key", false))
		drawer_searched = bool(saved.get("drawer", false))
		for id in saved.get("docs", []):
			if not docs.taken.has(id):
				docs.taken.append(id)
		player.battery = float(saved.get("battery", player.battery))
		player.torch_on = bool(saved.get("torch", true))
	cp.armed = true
	var st: Dictionary = cp.read_settings()
	if not st.is_empty():
		player.sens_h = float(st.get("sens_h", 1.0))
		player.sens_v = float(st.get("sens_v", 1.0))
		vol = float(st.get("vol", 0.9))
		bright = float(st.get("bright", 1.0))
		Q.set_preset(int(st.get("quality", Q.preset)))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	world_env.environment.adjustment_enabled = true
	_apply_bright()
	hud.set_quality_ui(Q.preset)
	hud.set_settings_values(player.sens_h, player.sens_v, vol, bright)
	hud.set_gfx(Q.NAMES[Q.preset])
	hud.set_subs(bool(st.get("subs", true)))
	if cp.cp.has("x"):
		player.global_position = Vector3(float(cp.cp["x"]), 0.05, float(cp.cp["z"]))
		player.yaw = float(cp.cp.get("yaw", 0.0))
		player.rotation.y = player.yaw
	# he comes back to a quiet wing: the Orderly is never left standing where the
	# save puts him, and never wakes up already hunting
	if orderly != null and orderly.NAV.size() > 0:
		var best := 10
		var far := -1.0
		for i in orderly.NAV.size():
			var d2: float = player.global_position.distance_to(Vector3(orderly.NAV[i].x, 0.0, orderly.NAV[i].y))
			if d2 > far:
				far = d2
				best = i
		orderly.global_position = Vector3(orderly.NAV[best].x, 0.0, orderly.NAV[best].y)
		orderly.node = best
		orderly.prev_node = best
		orderly.grace = 6.0
	orderly.active = false
	orderly.visible = false
	hud.set_battery(player.battery)
	hud.set_doc_count(docs.taken.size(), DOC_TOTAL)
	hud.show_title(true)
	_set_nv_ambient(false)
	if OS.has_feature("web"):
		joy_cb = JavaScriptBridge.create_callback(_js_joy)
		look_cb = JavaScriptBridge.create_callback(_js_look)
		yaw_cb = JavaScriptBridge.create_callback(_js_yaw)
		tp_cb_ref = JavaScriptBridge.create_callback(_js_teleport)
		ord_cb_ref = JavaScriptBridge.create_callback(_js_ord_pose)
		var win := JavaScriptBridge.get_interface("window")
		win.__swJoy = joy_cb
		win.__swLook = look_cb
		win.__swYaw = yaw_cb
		win.__swTeleport = tp_cb_ref
		win.__swOrdPose = ord_cb_ref
		nurse_cb = JavaScriptBridge.create_callback(_js_nurse)
		win.__swNurse = nurse_cb
		calm_cb = JavaScriptBridge.create_callback(_js_calm)
		win.__swCalm = calm_cb
		pitch_cb = JavaScriptBridge.create_callback(_js_pitch)
		win.__swPitch = pitch_cb
		rec_start_cb = JavaScriptBridge.create_callback(_js_rec_start)
		win.__swRecStart = rec_start_cb
		rec_end_cb = JavaScriptBridge.create_callback(_js_rec_end)
		win.__swRecEnd = rec_end_cb
		dump_cb = JavaScriptBridge.create_callback(_js_dump)
		win.__swDump = dump_cb
		kill_cb = JavaScriptBridge.create_callback(func(_a): _on_caught("He found you."); return 1)
		win.__swKill = kill_cb
		motes_cb = JavaScriptBridge.create_callback(_js_motes)
		win.__swMotes = motes_cb
		say_cb = JavaScriptBridge.create_callback(_js_say)
		win.__swSay = say_cb
		JavaScriptBridge.eval("window.__swReady=1;", true)

func _js_say(args: Array) -> int:
	if args.size() >= 1 and hud != null:
		hud.sound_cue(str(args[0]))
	return 1

func _js_joy(args: Array) -> void:
	if args.size() >= 2:
		debug_joy = Vector2(float(args[0]), float(args[1]))
		player.joy = debug_joy

func _js_look(args: Array) -> void:
	if args.size() >= 2:
		player.yaw -= float(args[0]) * 0.004
		player.pitch = clampf(player.pitch - float(args[1]) * 0.004, -1.15, 1.15)
		player.rotation.y = player.yaw
		player.head.rotation.x = player.pitch

func _js_yaw(args: Array) -> void:
	if args.size() >= 1:
		player.yaw = float(args[0])
		player.pitch = 0.0
		player.rotation.y = player.yaw
		player.head.rotation.x = 0.0

func _js_rec_start(_args: Array) -> void:
	if sfx != null:
		sfx.rec_start()

func _js_rec_end(_args: Array) -> void:
	if sfx == null:
		JavaScriptBridge.eval("window.__swTake='';window.__swTakeLen=-1;", true)
		return
	var b64: String = sfx.rec_end()
	JavaScriptBridge.eval("window.__swTakeLen=" + str(b64.length()) + ";", true)
	JavaScriptBridge.eval("window.__swTake='" + b64 + "';", true)

func _js_dump(_args: Array) -> void:
	if sfx == null:
		return
	var b64: String = sfx.dump_bank()
	JavaScriptBridge.eval("window.__swDumpLen=" + str(b64.length()) + ";window.__swDumpB='" + b64 + "';", true)

func _js_pitch(args: Array) -> void:
	if args.size() >= 1:
		player.pitch = float(args[0])
		player.head.rotation.x = player.pitch

func _js_motes(args: Array) -> int:
	if args.size() >= 1 and player != null and player.motes != null:
		var n := int(float(args[0]))
		player.motes.amount = n
		player.motes.emitting = n > 0
		if args.size() >= 2:
			var mesh := player.motes.draw_pass_1 as Mesh
			if mesh != null and mesh.material is StandardMaterial3D:
				var mm := mesh.material as StandardMaterial3D
				mm.albedo_color = Color(0.62, 0.56, 0.46, float(args[1]))
		print("[SW] motes n=", n)
	return 1

func _js_calm(_args: Array) -> void:
	orderly.active = false
	orderly.visible = false

func _js_ord_pose(args: Array) -> void:
	print("[SW] ordpose n=", args.size(), " a=", args)
	if args.size() >= 6:
		orderly.global_position = Vector3(float(args[0]), 0.0, float(args[1]))
		orderly.rotation.y = deg_to_rad(float(args[2]))
		orderly.pose(float(args[3]), float(args[4]), float(args[5]))

func _js_nurse(args: Array) -> void:
	if nurse == null or args.size() < 5:
		return
	nurse.global_position = Vector3(float(args[0]), 0.0, float(args[1]))
	nurse.rotation.y = deg_to_rad(float(args[2]))
	nurse.pose(float(args[3]), float(args[4]))

func _js_teleport(args: Array) -> void:
	if args.size() >= 2:
		player.global_position = Vector3(float(args[0]), 0.05, float(args[1]))
		player.velocity = Vector3.ZERO

func _begin() -> void:
	playing = true
	if OS.has_feature("web"):
		# the phone keeps audio suspended until a real touch; take it now
		JavaScriptBridge.eval("window.__swResume&&window.__swResume();", true)
		if sfx != null:
			sfx.play_test_tone(440.0, 2.5, 0.0)
	hud.show_title(false)
	player.set_look(true)

func _sky() -> void:
	# One CC0 panorama (Poly Haven, abandoned_tiled_room) as the light the room
	# sits in and the thing glossy surfaces reflect. It never shows as background:
	# this is indoors.
	var hdr := "res://tex/abandoned_tiled_room_1k.hdr"
	if not ResourceLoader.exists(hdr):
		return
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load(hdr)
	pano.energy_multiplier = 0.9
	var sky := Sky.new()
	sky.sky_material = pano
	var e: Environment = world_env.environment
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.32
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	base_ambient = 0.32
	print("[SW] sky: panorama ambient on")

func _apply_bright() -> void:
	var e: Environment = world_env.environment
	e.adjustment_enabled = true
	e.adjustment_brightness = clampf(bright, 0.4, 2.6)
	e.adjustment_contrast = 1.0
	e.adjustment_saturation = 1.0

func write_settings() -> void:
	if cp == null:
		return
	cp.write_settings({
		"sens_h": player.sens_h, "sens_v": player.sens_v,
		"vol": vol, "bright": bright, "quality": Q.preset,
		"subs": hud.subs_on,
	})

func _on_nv(on: bool) -> void:
	hud.set_nv(on)
	_set_nv_ambient(on)

func _set_nv_ambient(on: bool) -> void:
	var e: Environment = world_env.environment
	if on:
		e.ambient_light_energy = 0.50
		e.ambient_light_color = Color(0.42, 0.72, 0.50)
		e.fog_light_color = Color(0.05, 0.11, 0.07)
	else:
		e.ambient_light_energy = base_ambient
		e.ambient_light_color = Color(0.20, 0.24, 0.30)
		e.fog_light_color = Color(0.030, 0.034, 0.044)

# ---------------------------------------------------------------- what he can reach
func _nearest() -> Dictionary:
	var p: Vector3 = player.global_position
	var best := {}
	var bd := 2.4
	var d = doors.near(p, 2.2)
	if d != null:
		bd = p.distance_to(d["centre"])
		best = {"kind": "door", "ref": d}
	var pa = docs.near(p, 1.9)
	if pa != null:
		var pd: float = p.distance_to((pa["node"] as Node3D).global_position)
		if pd < bd:
			bd = pd
			best = {"kind": "doc", "ref": pa}
	if not drawer_searched:
		var dd: float = p.distance_to(DRAWER)
		if dd < 1.7 and dd < bd:
			bd = dd
			best = {"kind": "drawer", "ref": DRAWER}
	return best

func _use() -> void:
	if not playing or dead or pause:
		return
	var n := _nearest()
	if n.is_empty():
		return
	match n["kind"]:
		"door":
			var msg: String = doors.use(n["ref"], has_key)
			if msg != "":
				hud.toast(msg, 2.0)
			sfx.play("door", -6.0, randf_range(0.9, 1.1))
		"doc":
			var id: String = docs.take(n["ref"])
			if id != "":
				sfx.play("paper", -8.0, randf_range(0.95, 1.1))
				_open_doc(id)
		"drawer":
			drawer_searched = true
			has_key = true
			if cp != null:
				cp.write()
			sfx.play("fit", -6.0, 1.0)
			sfx.play("pickup", -8.0, 1.0)
			hud.toast("A key, and a maintenance note.", 2.2)
			_on_doc_taken("fuseboxNote")
			_open_doc("fuseboxNote")

func _open_doc(id: String) -> void:
	if not docs.TEXT.has(id):
		return
	pause = true
	player.joy = Vector2.ZERO
	hud.hide_doc()
	hud.show_doc(docs.title(id), docs.body(id))
	hud.bag_panel.visible = false
	hud.sound_cue("doc")

func _close_doc() -> void:
	pause = false
	hud.hide_doc()

func _open_bag() -> void:
	pause = true
	var entries: Array = []
	for id in docs.taken:
		entries.append({"id": id, "title": docs.title(id)})
	hud.show_bag(entries)

func _on_doc_taken(id: String) -> void:
	if not docs.taken.has(id):
		docs.taken.append(id)
	if cp != null:
		cp.write()
	hud.set_doc_count(docs.taken.size(), DOC_TOTAL)
	if docs.taken.size() >= DOC_TOTAL:
		hud.toast("That is all of it. The register was never lost.", 4.0)

func _on_caught(reason: String) -> void:
	if CHAPTER <= 1:
		return
	if dead or not playing:
		return
	dead = true
	player.dead = true
	sfx.play("death", -2.0, 1.0)
	player.set_look(false)
	hud.show_dead(true, reason if reason != "" else "He found you.")
	await get_tree().create_timer(2.4).timeout
	var sp: Dictionary = cp.spawn_point()
	print("[SW] respawn at ", sp)
	player.respawn_at(Vector3(float(sp["x"]), 0.05, float(sp["z"])), float(sp.get("yaw", 0.0)))
	orderly.global_position = Vector3(0, 0, -20.4)
	orderly.mode = "patrol"
	orderly.node = 10
	orderly.visible = false
	orderly.grace = 4.0
	hud.show_dead(false)
	cp.check(player.global_position, player.yaw)
	player.set_look(true)
	sfx.play("wake", -10.0, 1.0)
	hud.toast(reason if reason != "" else "He found you.", 3.6)
	dead = false

func _update_sightings(delta: float) -> void:
	# Chapter one: he is never a threat. He stands somewhere far away for a moment
	# and is gone before you can close the distance.
	if CHAPTER > 1 or not SIGHTINGS_ON:
		return
	if sighting_t > 0.0:
		sighting_t -= delta
		if sighting_t <= 0.0:
			orderly.visible = false
		return
	if dead or not playing or pause:
		return
	for i in SIGHTINGS.size():
		if sightings_done.has(i):
			continue
		var sg: Dictionary = SIGHTINGS[i]
		if player.global_position.distance_to(Vector3(0.0, 0.0, float(sg["tz"]))) > float(sg["tr"]):
			continue
		sightings_done[i] = true
		orderly.global_position = Vector3(float(sg["fx"]), 0.0, float(sg["fz"]))
		var d: Vector3 = player.global_position - orderly.global_position
		orderly.rotation.y = atan2(d.x, d.z)
		orderly.pose(0.0, 0.0, 0.0)
		sighting_t = float(sg["hold"])
		if sfx != null:
			sfx.play(String(sg["cue"]), float(sg["vol"]))
		break

func _process(delta: float) -> void:
	frames += 1
	if frames == 90:
		print("[SW] sfx=", sfx, " in_tree=", (sfx != null and sfx.is_inside_tree()))
		if sfx != null:
			sfx.attach(orderly)
	if playing and not dead and cp != null:
		cp.check(player.global_position, player.yaw)
	_update_sightings(delta)
	if sfx != null and sfx.has_method("update"):
		var mdist: float = player.global_position.distance_to(orderly.global_position)
		sfx.update(delta, {
			"moving": Vector2(player.velocity.x, player.velocity.z).length() > 0.6 and playing and not dead and not pause,
			"running": player.sprinting,
			"stamina": player.stamina,
			"monster_dist": mdist,
			"monster_awake": orderly.visible and orderly.active,
			"monster_chasing": orderly.mode == "hunt",
		})
	if playing and not dead:
		if pause:
			player.joy = Vector2.ZERO
		elif debug_joy != Vector2.ZERO:
			player.joy = debug_joy
		else:
			player.joy = hud.stick_vector()
		player.look(hud.take_look())
		var n := _nearest()
		match n.get("kind", ""):
			"door":
				hud.show_use(true)
				hud.set_prompt(doors.label(n["ref"]))
			"doc":
				hud.show_use(true)
				hud.set_prompt("READ")
			"drawer":
				hud.show_use(true)
				hud.set_prompt("SEARCH")
			_:
				hud.show_use(player.near_battery != null)
				hud.set_prompt("TAKE")
		if player.near_battery != null and n.is_empty():
			hud.show_use(true)
			hud.set_prompt("TAKE")
	if frames % 5 == 0 and OS.has_feature("web"):
		var d: float = player.global_position.distance_to(orderly.global_position)
		JavaScriptBridge.eval("window.__sw={p:%s,f:%d,b:%.3f,t:%s,n:%s,m:'%s',d:%.2f,x:%.2f,z:%.2f,run:%s,vis:%s,key:%s,docs:%d,pr:'%s',dead:%s,sens:%.2f,vol:%.2f,br:%.2f,ox:%.2f,oz:%.2f,oyaw:%.2f,om:'%s'};" % [
			str(playing), frames, player.battery, str(player.torch_on), str(player.nv_on), str(orderly.mode), d,
			player.global_position.x, player.global_position.z, str(player.sprinting), str(orderly.visible),
			str(has_key), docs.taken.size(), hud.prompt_label, str(dead), player.sens_h, vol, bright,
			orderly.global_position.x, orderly.global_position.z, orderly.rotation.y, str(orderly.mode)], true)
		if sfx != null:
			JavaScriptBridge.eval("window.__swa={n:" + str(sfx.bank.size()) + ",ok:" + str(sfx.ready_ok) + ",bed:" + str(sfx.bed.volume_db) + ",growl:" + str(sfx.growl.volume_db) + ",fear:" + str(sfx.fear) + ",cap:" + str(sfx.cap != null) + ",play:" + str(sfx.bed.playing) + ",pos:" + str(sfx.bed.get_playback_position()) + ",master:" + str(AudioServer.get_bus_volume_db(0)) + ",mute:" + str(AudioServer.is_bus_mute(0)) + ",dev:'" + AudioServer.get_output_device() + "',rate:" + str(AudioServer.get_mix_rate()) + ",pk:" + str(AudioServer.get_bus_peak_volume_left_db(0, 0)) + ",pk2:" + str(AudioServer.get_bus_peak_volume_right_db(0, 0)) + ",mixage:" + str(AudioServer.get_time_since_last_mix()) + ",dmax:" + str(sfx.probe_max("bed")) + ",dlen:" + str(sfx.bank["bed"].data.size()) + ",tone:" + str(AudioServer.get_bus_peak_volume_left_db(0, 0)) + ",dfmt:" + str(sfx.bank["bed"].format) + ",drate:" + str(sfx.bank["bed"].mix_rate) + "};", true)
		JavaScriptBridge.eval("window.__swcp={zone:'" + str(cp.cp.get("zone", "")) + "',x:" + str(cp.cp.get("x", -99)) + ",z:" + str(cp.cp.get("z", -99)) + ",armed:" + str(cp.armed) + "};", true)
		JavaScriptBridge.eval("window.__swq={merged:%s,before:%d,after:%d,preset:%d,tex:%.2f};" % [
			str(Q.merged), Q.stat_meshes_before, Q.stat_meshes_after, Q.preset, Q.tex_scale()], true)
