extends Node3D
## The body the camera rides behind. CC0 Quaternius base character, animated
## from the CC0 Universal Animation Library: both are the same 65-joint rig, so
## the clips drop straight on with no retargeting and nothing bought.
##
## The camera sits behind the right shoulder (see the Player node in the level),
## so what is in frame is her back, her shoulders and the swing of her arm.

const MODEL := "res://assets/characters/Female.glb"
const CLIPS := "res://assets/characters/UAL1_Standard.glb"

var model: Node3D
var ap: AnimationPlayer
var cur := ""
var speed := 0.0

func _ready() -> void:
	var ps := load(MODEL) as PackedScene
	if ps == null:
		push_warning("[SW] no body model")
		return
	model = ps.instantiate()
	# the glTF character faces +z; the player's forward is -z
	model.rotation.y = PI
	add_child(model)
	ap = _find_ap(model)
	var cps := load(CLIPS) as PackedScene
	if cps != null and ap != null:
		var lib := cps.instantiate()
		var lap := _find_ap(lib)
		if lap != null:
			for n in lap.get_animation_list():
				var a: Animation = lap.get_animation(n).duplicate(true)
				ap.add_animation(n, a)
			print("[SW] body clips: ", ap.get_animation_list().size())
		lib.queue_free()
	if ap != null:
		ap.root_node = ap.get_path_to(model)
		play("Idle_Loop")

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null

func play(n: String) -> void:
	if ap == null or not ap.has_animation(n) or n == cur:
		return
	cur = n
	ap.play(n, 0.20)

## Called every physics frame by the player. The clip decides the stride; we
## only match its speed to how fast she is actually going.
func drive(sp: float, running: bool, crouching: bool) -> void:
	speed = sp
	if ap == null:
		return
	var want := "Idle_Loop"
	var base := 1.0
	if crouching:
		want = "Crouch_Fwd_Loop" if sp > 0.2 else "Crouch_Idle_Loop"
		base = 1.4
	elif sp > 0.25:
		want = "Sprint_Loop" if running else "Walk_Loop"
		base = 5.2 if running else 2.4
	play(want)
	if sp > 0.25:
		ap.speed_scale = clampf(sp / base, 0.55, 1.9)
	else:
		ap.speed_scale = 1.0
