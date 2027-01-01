extends Node
## Where he starts again. A checkpoint is a zone he walks into, plus everything
## he has already done; dying puts him back at the last one with his progress,
## and reloading the page does the same. Nothing is shown on screen when it
## happens: he just finds himself where he was.

const PATH := "user://silentward.cfg"

## z is where the zone starts; spawn_z is where he comes back, a step inside it so
## he is never left standing on the line (a float32 position on the boundary reads
## as the zone behind him and the save slips backwards).
const ZONES := [
	{"id": "reception", "z": 6.4, "x": 0.0, "yaw": 0.0, "spawn_z": 6.4},
	{"id": "corridor", "z": -1.9, "x": 0.0, "yaw": 0.0, "spawn_z": -2.6},
	{"id": "wards", "z": -13.4, "x": 0.0, "yaw": 0.0, "spawn_z": -14.2},
]
const EDGE := 0.06

var cp := {}
var armed := false
var game: Node = null

func bind(g: Node) -> void:
	game = g

func read() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return {}
	return c.get_value("save", "data", {})

func write() -> void:
	if not armed or game == null:
		return
	var c := ConfigFile.new()
	c.load(PATH)
	c.set_value("save", "data", snapshot())
	c.save(PATH)

## Settings live beside the progress, not in it: changing the volume must not
## need a checkpoint, and a new game must not wipe his settings.
func write_settings(d: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(PATH)
	c.set_value("settings", "data", d)
	c.save(PATH)

func read_settings() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return {}
	return c.get_value("settings", "data", {})

func snapshot() -> Dictionary:
	var d := {}
	d["cp"] = cp
	d["key"] = game.has_key
	d["drawer"] = game.drawer_searched
	d["docs"] = game.docs.taken.duplicate()
	d["battery"] = game.player.battery
	d["torch"] = game.player.torch_on
	return d

## Put him back where the save says, and hand back the progress it holds.
func apply(data: Dictionary) -> Dictionary:
	if data.is_empty():
		armed = true
		return {}
	cp = data.get("cp", {})
	armed = true
	return data

func spawn_point() -> Dictionary:
	if cp.has("x"):
		return cp
	return {"x": ZONES[0]["x"], "z": ZONES[0]["z"], "yaw": ZONES[0]["yaw"]}

## Called every frame while playing: has he reached a new part of the wing?
func check(p: Vector3, yaw: float) -> void:
	if not armed or game == null or game.dead:
		return
	var idx := 0
	for i in ZONES.size():
		if p.z <= float(ZONES[i]["z"]) + EDGE:
			idx = i
	# the wing remembers how far he got: walking back to the reception never
	# takes away the checkpoint he has already earned
	if int(cp.get("i", -1)) >= idx:
		return
	var pick: Dictionary = ZONES[idx]
	cp = {"i": idx, "zone": pick["id"], "x": pick["x"], "z": pick["spawn_z"], "yaw": pick["yaw"]}
	write()
