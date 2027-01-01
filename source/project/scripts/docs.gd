extends Node3D
## Every piece of paper in chapter one, in one place: what it says, and where it
## is lying. Text is the browser build's English; the Arabic pass comes with the
## language toggle.

signal doc_taken(id: String)

const TEXT := {
	"log": ["RECEPTION LOG  .  14 OCT 2008", "Last entry, 02:40.\n\nFire reported in the east wing. Staff evacuated. Every patient is accounted for except the ones in Ward 13.\n\nNobody wrote a second entry. The building was sealed that night."],
	"orderly": ["STAFF NOTICE  .  NIGHT SHIFT", "The orderly on nights is not to be spoken to.\n\nHe does not answer, he does not stop, and he does not like the torch in his face.\n\nIf you hear him in the corridor, stand still and let him pass. If he stops, do not run.\n\nHe listens for footsteps, not for breathing."],
	"fuseboxNote": ["MAINTENANCE  .  WARD RING", "The ward ring is on the board in reception, left of the corridor mouth.\n\nThe board was stripped when the building was sealed. The fuse is in the top drawer of the desk.\n\nFit it and the ring comes back. Do not leave the ward dark with her in it."],
	"ledger": ["WARD 13  .  NIGHT LOG", "Three nights running the bed is empty at the 03:00 round.\n\nShe is always back by 04:00, feet wet.\n\nDr. Kamal says to stop writing it down."],
	"file047": ["PATIENT 047  .  WARD 13", "Bed 13-B. Subject does not sleep.\n\nShe is heard singing between 02:00 and 03:00. No nurse is assigned to her at that hour.\n\nWhen asked where she learned the song, she said her brother taught her.\n\nHe is not on any visitor list."],
	"burnreport": ["FIRE INVESTIGATION  .  EAST WING  .  15 OCT 2008", "Origin: the records room, north wall, where the cabinets stood.\n\nNo accelerant was found. The door was locked from the inside.\n\nOne body was recovered and never identified. The Ward 13 admission register was not recovered at all.\n\nThe wing was sealed rather than repaired. Recommendation: leave it sealed."],
	"register": ["WARD 13  .  ADMISSION REGISTER", "The register that was never recovered.\n\n047  HASSAN, MARIAM  .  admitted 03 / 1998  .  not discharged\n\nThe last page has one line added in pencil, years after the fire:\n\nShe is still in bed 13-B. Someone still sings at two."],
}

const PLACED := [
	{"id": "log", "pos": Vector3(-2.0, 1.00, -1.55)},
	{"id": "orderly", "pos": Vector3(-1.52, 1.62, -12.1)},
	{"id": "ledger", "pos": Vector3(-6.60, 0.606, -12.30)},
	{"id": "file047", "pos": Vector3(-3.2, 0.72, -17.55)},
	{"id": "burnreport", "pos": Vector3(4.6, 0.79, -19.4)},
	{"id": "register", "pos": Vector3(8.2, 1.44, -17.3)},
]

var papers: Array = []
var taken: Array = []

func _ready() -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.50, 0.48, 0.41)
	paper.roughness = 0.96
	paper.emission_enabled = true
	paper.emission = Color(0.20, 0.18, 0.13)
	paper.emission_energy_multiplier = 0.30
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(0.16, 0.15, 0.13)
	card.roughness = 0.98
	for p in PLACED:
		var n := Node3D.new()
		n.position = p["pos"]
		n.rotation.y = float(p["pos"].x * 0.7)
		add_child(n)
		# a sheet, not a slab: a card cover with two pages folded over it, the
		# near page lying a little higher than the far one, and the fold in between
		var back := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.212, 0.004, 0.292)
		back.mesh = bb
		back.material_override = card
		back.position = Vector3(0.0, 0.002, 0.0)
		back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(back)
		var left := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.100, 0.006, 0.286)
		left.mesh = lb
		left.material_override = paper
		left.position = Vector3(-0.055, 0.007, -0.001)
		left.rotation.z = 0.030
		left.rotation.x = -0.012
		left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(left)
		var right := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.104, 0.006, 0.286)
		right.mesh = rb
		right.material_override = paper
		right.position = Vector3(0.054, 0.011, 0.001)
		right.rotation.z = -0.024
		right.rotation.x = 0.009
		right.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(right)
		var fold := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.006, 0.010, 0.284)
		fold.mesh = fb
		fold.material_override = card
		fold.position = Vector3(0.0, 0.008, 0.0)
		fold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(fold)
		papers.append({"id": p["id"], "node": n})

func near(p: Vector3, radius := 2.0):
	var best = null
	var bd := radius
	for pa in papers:
		var dist: float = p.distance_to((pa["node"] as Node3D).global_position)
		if dist < bd:
			bd = dist
			best = pa
	return best

func take(pa) -> String:
	if pa == null:
		return ""
	var id: String = pa["id"]
	(pa["node"] as Node3D).queue_free()
	papers.erase(pa)
	if not taken.has(id):
		taken.append(id)
	taken_emit(id)
	return id

func taken_emit(id: String) -> void:
	emit_signal("doc_taken", id)

func title(id: String) -> String:
	return TEXT[id][0] if TEXT.has(id) else ""

func body(id: String) -> String:
	return TEXT[id][1] if TEXT.has(id) else ""
