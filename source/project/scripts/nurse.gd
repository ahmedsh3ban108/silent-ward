extends Node3D
## PARKED. The real rigged nurse (Quaternius Female.glb + Walk_Loop, both CC0)
## is downloaded and the rig match is proven; the build script for her is kept
## at /workspace/godot/assets/nurse_glb.gd.txt and the two .glb files at
## /workspace/godot/assets/quaternius/. She is out of the level until the her
## pass comes back around, so nothing about her ships or costs size here.
##
## Interface kept for scripts/game.gd and the __swNurse capture hook.

var speed := 0.0
var active := false
var phase := 0.0

func pose(p: float, spd: float) -> void:
	phase = p
	speed = spd
