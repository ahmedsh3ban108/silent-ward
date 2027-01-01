extends SceneTree
func _init() -> void:
	var m := (load("res://assets/characters/Female.glb") as PackedScene).instantiate()
	root.add_child(m)
	var sk := _find_sk(m)
	if sk != null:
		var n := sk.get_bone_count()
		var out := PackedStringArray()
		for i in n:
			out.append("%d:%s" % [i, sk.get_bone_name(i)])
		print("BONES(", n, ")=", ", ".join(out))
		for b in ["pelvis", "thigh_L", "thigh_R", "spine_02", "spine_01"]:
			var idx := sk.find_bone(b)
			print("  ", b, " idx=", idx, " rest=", sk.get_bone_rest(idx).origin if idx >= 0 else Vector3.ZERO)
	quit()
func _find_sk(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_sk(c)
		if r != null:
			return r
	return null
