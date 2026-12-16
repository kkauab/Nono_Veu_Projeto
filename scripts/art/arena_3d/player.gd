extends "res://scripts/art/senu_quaternius_v12/player.gd"
const Rig = preload("res://scripts/art/arena_3d/rig.gd")
var stage: Node3D

func _ready() -> void:
	super._ready()
	died.connect(func() -> void: presentation.begin_action("death", _time, 1.2, "death"))

func _make_presentation() -> Node2D:
	var view := Rig.new()
	view.stage = stage
	return view
