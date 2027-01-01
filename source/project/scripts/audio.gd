extends Node
## Every noise in the game, generated here. No audio files, the same way the
## browser build did it: noise bursts and swept tones, synthesised into
## AudioStreamWAV buffers at load, then played with gain and pitch.
##
## Two continuous layers carry the mood: a low bed that ducks under fear, and the
## thing's growl, which is a 3D player on the Orderly so distance does the work.

signal cue(kind: String)

const RATE := 44100
const MIX_DB := 6.0
const TAU_F := 6.283185307179586

var bank := {}
var pool: Array = []
var pool_i := 0
var bed: AudioStreamPlayer
var growl: AudioStreamPlayer3D
var monstep: AudioStreamPlayer3D
var fear := 0.0
var step_t := 0.0
var breath_t := 2.0
var heart_t := 0.0
var amb_t := 8.0
var dist_t := 12.0
var mon_t := 0.0
var ready_ok := false
var cap: AudioEffectCapture = null

## A plain full-scale 440 Hz tone, to prove the driver and the bus, not the bank.
var test_player: AudioStreamPlayer = null

func play_test_tone(freq: float, seconds: float, vol_db: float) -> void:
	var n := int(seconds * 44100.0)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var v: float = sin(TAU_F * freq * float(i) / 44100.0) * 0.9
		var s: int = int(round(v * 32000.0))
		if s < 0:
			s += 65536
		bytes.encode_u16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 44100
	w.stereo = false
	w.data = bytes
	if test_player == null:
		test_player = AudioStreamPlayer.new()
		test_player.bus = "Master"
		add_child(test_player)
	test_player.stream = w
	test_player.volume_db = vol_db
	test_player.play()

func _wants_capture() -> bool:
	if not OS.has_feature("web"):
		return true
	return str(JavaScriptBridge.eval("location.search.indexOf('rec=1')>=0", true)) == "true"

func _ready() -> void:
	_build()
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		pool.append(p)
	bed = AudioStreamPlayer.new()
	bed.stream = bank["bed"]
	bed.volume_db = -16.0
	add_child(bed)
	bed.play()
	growl = AudioStreamPlayer3D.new()
	growl.stream = bank["growl"]
	growl.volume_db = -60.0
	growl.max_distance = 18.0
	growl.unit_size = 4.0
	add_child(growl)
	growl.play()
	monstep = AudioStreamPlayer3D.new()
	monstep.stream = bank["monstep"]
	monstep.volume_db = -60.0
	monstep.max_distance = 16.0
	monstep.unit_size = 5.0
	add_child(monstep)
	# A tap on the Master bus, for measuring only. It is off unless the page asks
	# for it with ?rec=1: a capture ring on the Master bus has no business in the
	# build a player runs.
	if _wants_capture():
		cap = AudioEffectCapture.new()
		cap.buffer_length = 6.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), cap)
	ready_ok = true
	print("[SW] audio: ", bank.size(), " streams generated")

# ------------------------------------------------------------------ synthesis
func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: float = clampf(samples[i], -1.0, 1.0)
		var s: int = int(round(v * 32000.0))
		if s < 0:
			s += 65536
		bytes.encode_u16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	# stereo, because every mixer he might be on accepts it without argument
	w.stereo = true
	var st := PackedByteArray()
	st.resize(bytes.size() * 2)
	for i in range(bytes.size() / 2):
		var lo: int = bytes.decode_u16(i * 2)
		st.encode_u16(i * 4, lo)
		st.encode_u16(i * 4 + 2, lo)
	w.data = st
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

## A noise burst through a one-pole band, with an exponential envelope: this is
## the browser build's burst().
func _burst(dur: float, freq: float, q: float, vol: float, attack: float, sweep: float, lp: bool) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq * 13.0 + dur * 977.0)
	var y1 := 0.0
	var y2 := 0.0
	var a := 0.0
	var atk: float = maxf(attack, 0.0005)
	for i in range(n):
		var t := float(i) / RATE
		var k: float = clampf(t / dur, 0.0, 1.0)
		var f: float = lerpf(freq, maxf(sweep, 30.0), k) if sweep > 0.0 else freq
		var w: float = TAU_F * f / float(RATE)
		var x: float = rng.randf_range(-1.0, 1.0)
		# two cascaded one-pole sections standing in for a resonant band
		var c: float = 1.0 - exp(-w)
		y1 += c * (x - y1)
		y2 += c * (y1 - y2)
		var sig: float = y2 if not lp else y1
		if q > 1.5:
			sig = (y2 - y1 * 0.6) * q * 0.6
		var env := 1.0
		if t < atk:
			env = t / atk
		else:
			env = exp(-(t - atk) / maxf(dur - atk, 0.001) * 4.2)
		out[i] = sig * env * vol
		a += 0.0
	return _wav(out, false)

## A swept tone, the browser build's tone().
func _tone(dur: float, freq: float, to: float, vol: float, attack: float, shape: String) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var atk: float = maxf(attack, 0.0005)
	for i in range(n):
		var t := float(i) / RATE
		var k: float = clampf(t / dur, 0.0, 1.0)
		var f: float = lerpf(freq, maxf(to, 20.0), k)
		ph += TAU_F * f / float(RATE)
		var s := 0.0
		match shape:
			"saw":
				s = fmod(ph / TAU_F, 1.0) * 2.0 - 1.0
			"square":
				s = 1.0 if fmod(ph / TAU_F, 1.0) < 0.5 else -1.0
			"tri":
				var u := fmod(ph / TAU_F, 1.0)
				s = 4.0 * absf(u - 0.5) - 1.0
			_:
				s = sin(ph)
		var env := 1.0
		if t < atk:
			env = t / atk
		else:
			env = exp(-(t - atk) / maxf(dur - atk, 0.001) * 3.6)
		out[i] = s * env * vol
	return _wav(out, false)

func _bed() -> AudioStreamWAV:
	var n := int(2.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		out[i] = (sin(TAU_F * 44.0 * t) + sin(TAU_F * 58.5 * t) * 0.7) * 0.5
	return _wav(out, true)

## The growl: a saw at 47 Hz behind a lowpass, its pitch nudged at 0.7 Hz.
func _growl() -> AudioStreamWAV:
	var n := int(2.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var f := 47.0 + sin(TAU_F * 0.7 * t) * 9.0
		ph += TAU_F * f / float(RATE)
		var s := fmod(ph / TAU_F, 1.0) * 2.0 - 1.0
		lp += 0.09 * (s - lp)
		out[i] = lp
	return _wav(out, true)

func _build() -> void:
	bank["bed"] = _bed()
	bank["growl"] = _growl()
	bank["step"] = _burst(0.16, 340.0, 1.4, 0.30, 0.005, 160.0, false)
	bank["step_hard"] = _burst(0.16, 430.0, 1.4, 0.34, 0.005, 170.0, false)
	bank["monstep"] = _burst(0.2, 118.0, 1.2, 0.42, 0.008, 70.0, false)
	bank["breath"] = _burst(0.65, 700.0, 0.6, 0.10, 0.16, 420.0, true)
	bank["breath_hard"] = _burst(0.5, 700.0, 0.6, 0.17, 0.16, 420.0, true)
	bank["heart"] = _tone(0.16, 62.0, 40.0, 0.30, 0.008, "sin")
	bank["heart2"] = _tone(0.14, 52.0, 34.0, 0.21, 0.008, "sin")
	bank["click"] = _burst(0.05, 2400.0, 1.0, 0.18, 0.001, 0.0, false)
	bank["door"] = _burst(1.4, 900.0, 0.9, 0.22, 0.15, 180.0, false)
	bank["creak"] = _burst(1.15, 640.0, 3.4, 0.05, 0.28, 110.0, false)
	bank["paper"] = _burst(0.22, 2200.0, 0.9, 0.13, 0.01, 900.0, false)
	bank["pickup"] = _tone(0.18, 620.0, 900.0, 0.14, 0.01, "tri")
	bank["fit"] = _burst(0.3, 180.0, 1.2, 0.28, 0.004, 80.0, false)
	bank["wake"] = _tone(1.8, 120.0, 48.0, 0.28, 0.05, "saw")
	bank["death"] = _tone(1.6, 220.0, 34.0, 0.34, 0.01, "saw")
	bank["win"] = _tone(0.5, 330.0, 660.0, 0.16, 0.02, "sin")
	bank["ambient"] = _burst(1.6, 220.0, 2.5, 0.06, 0.5, 90.0, true)

# ------------------------------------------------------------------ playback
func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not bank.has(name):
		return
	var p: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = bank[name]
	p.volume_db = vol_db + MIX_DB
	p.pitch_scale = maxf(0.05, pitch)
	p.play()
	emit_signal("cue", name)

func attach(monster: Node3D) -> void:
	if monster == null:
		return
	if growl.get_parent() != monster:
		growl.reparent(monster, false)
	if monstep.get_parent() != monster:
		monstep.reparent(monster, false)

## Called every frame while playing. s carries what the mix needs to know.
func update(dt: float, s: Dictionary) -> void:
	if not ready_ok:
		return
	var mdist: float = float(s.get("monster_dist", 40.0))
	var awake: bool = bool(s.get("monster_awake", false))
	var chasing: bool = bool(s.get("monster_chasing", false))
	var near: float = clampf(1.0 - mdist / 14.0, 0.0, 1.0)
	var target: float = 0.0
	if awake:
		target = 0.10 + near * near * 0.85
	if chasing:
		target = minf(1.0, target + 0.25)
	fear = lerpf(fear, near if awake else 0.0, clampf(dt * 1.4, 0.0, 1.0))
	growl.volume_db = lerpf(growl.volume_db, linear_to_db(maxf(target * 0.35, 0.0001)), clampf(dt * 3.0, 0.0, 1.0))
	growl.pitch_scale = 1.0 + near * 0.18

	# the bed ducks under fear, the way the browser build did it
	bed.volume_db = lerpf(bed.volume_db, linear_to_db(0.16 * (1.0 - minf(0.65, fear * 0.8))), clampf(dt * 1.2, 0.0, 1.0))

	if bool(s.get("moving", false)):
		step_t -= dt
		if step_t <= 0.0:
			play("step_hard" if bool(s.get("running", false)) else "step",
				-8.0 if bool(s.get("running", false)) else -13.0,
				randf_range(0.92, 1.10))
			step_t = 0.34 if bool(s.get("running", false)) else 0.52
	else:
		step_t = minf(step_t, 0.18)

	var stam: float = float(s.get("stamina", 1.0))
	var spent: float = 1.0 - clampf(stam, 0.0, 1.0)
	breath_t -= dt
	if breath_t <= 0.0:
		var hard: bool = fear > 0.45 or spent > 0.45
		play("breath_hard" if hard else "breath", -10.0 if hard else -16.0, randf_range(0.95, 1.05))
		breath_t = maxf(0.85, 3.6 - fear * 1.9 - spent * 1.7)

	var beat: float = maxf(fear, spent * 0.75)
	heart_t -= dt
	if heart_t <= 0.0 and beat > 0.08:
		play("heart", -18.0 + beat * 12.0, 1.0)
		heart_t = maxf(0.55, 1.35 - beat * 0.75)

	if awake and mdist < 13.0:
		mon_t -= dt
		if mon_t <= 0.0:
			monstep.volume_db = -6.0
			monstep.pitch_scale = randf_range(0.92, 1.08)
			monstep.play()
			mon_t = 0.42 if chasing else 0.85

	amb_t -= dt
	if amb_t <= 0.0:
		play("ambient", -20.0, randf_range(0.9, 1.1))
		amb_t = 11.0 + randf() * 14.0

	dist_t -= dt
	if dist_t <= 0.0:
		play("creak", -24.0, randf_range(0.85, 1.2))
		dist_t = 13.0 + randf() * 16.0


# ------------------------------------------------------------------ recording
func rec_start() -> void:
	if cap != null:
		cap.clear_buffer()

func rec_end() -> String:
	if cap == null:
		return ""
	var frames: int = cap.get_frames_available()
	if frames <= 0:
		return ""
	var buf: PackedVector2Array = cap.get_buffer(frames)
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 4)
	for i in range(buf.size()):
		var l: int = int(clampf(buf[i].x, -1.0, 1.0) * 32000.0)
		var r: int = int(clampf(buf[i].y, -1.0, 1.0) * 32000.0)
		if l < 0:
			l += 65536
		if r < 0:
			r += 65536
		bytes.encode_u16(i * 4, l)
		bytes.encode_u16(i * 4 + 2, r)
	return Marshalls.raw_to_base64(bytes)

## What the stream actually holds, not what was synthesised into it.
func probe_max(k: String) -> float:
	if not bank.has(k):
		return -1.0
	var d: PackedByteArray = bank[k].data
	var n: int = mini(d.size() / 2, 4000)
	var m := 0.0
	for i in range(n):
		var v: float = absf(float(d.decode_s16(i * 2)) / 32768.0)
		if v > m:
			m = v
	return m

func mix_rate() -> int:
	return int(AudioServer.get_mix_rate())


## The bank as one WAV, straight out of the buffers the game plays, so the sounds
## themselves can be heard and measured outside the engine.
func dump_bank() -> String:
	var order := ["bed", "growl", "step", "step_hard", "monstep", "breath",
		"breath_hard", "heart", "heart2", "click", "door", "creak", "paper",
		"pickup", "fit", "wake", "death", "win", "ambient"]
	var samples := PackedFloat32Array()
	var gaps := {}
	for k in order:
		var w: AudioStreamWAV = bank.get(k)
		if w == null:
			continue
		# the continuous layers are mixed far below this in the game; match that
		var g: float = 0.10 if k == "bed" else (0.22 if k == "growl" else 1.0)
		var raw: PackedByteArray = w.data
		var n: int = raw.size() / 2
		for i in range(n):
			var v: int = raw.decode_u16(i * 2)
			if v > 32767:
				v -= 65536
			samples.append(float(v) / 32000.0 * g)
		# a short gap so each sound is heard on its own
		for i in range(int(0.12 * RATE)):
			samples.append(0.0)
	var bytes := PackedByteArray()
	bytes.resize(44 + samples.size() * 2)
	bytes.encode_u32(0, 0x46464952)
	bytes.encode_u32(4, 36 + samples.size() * 2)
	bytes.encode_u32(8, 0x45564157)
	bytes.encode_u32(12, 0x20746d66)
	bytes.encode_u32(16, 16)
	bytes.encode_u16(20, 1)
	bytes.encode_u16(22, 1)
	bytes.encode_u32(24, RATE)
	bytes.encode_u32(28, RATE * 2)
	bytes.encode_u16(32, 2)
	bytes.encode_u16(34, 16)
	bytes.encode_u32(36, 0x61746164)
	bytes.encode_u32(40, samples.size() * 2)
	for i in range(samples.size()):
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		if v < 0:
			v += 65536
		bytes.encode_u16(44 + i * 2, v)
	return Marshalls.raw_to_base64(bytes)
