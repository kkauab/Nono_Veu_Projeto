extends "res://scripts/art/senu_quaternius_v12/presentation.gd"
## The v12 motion sampler can draw into the shared arena instead of an actor viewport.
const Stage = preload("res://scripts/art/arena_3d/stage.gd")
var stage: Node3D
var base_shadow: MeshInstance3D
var foot_shadows: Array[MeshInstance3D] = []
var heading_offset := 0.0
var sweep_turn := 0.0

func _ready() -> void:
	specification = JSON.parse_string(FileAccess.get_file_as_string(SPEC_PATH))
	_setup_model(stage)
	mode = 1
	set_weapon(0)
	base_shadow = stage.make_shadow(Vector2(.32, .21), .24)
	for i in range(foot_bones.size()):
		foot_shadows.append(stage.make_shadow(Vector2(.124, .13), .53))
	pose_at("idle", 0, 0)

func _sample_ground_contacts() -> void:
	model.position = Stage.ground(get_parent().global_position.round())
	model.rotation.y += heading_offset
	if not is_zero_approx(sweep_turn):
		# Let the lead foot pivot in place during the sweep.
		var foot := skeleton.get_bone_global_pose(foot_bones[1]).origin
		var planted := skeleton.to_global(foot)
		model.rotate_y(sweep_turn)
		var drift := planted - skeleton.to_global(foot)
		model.position += Vector3(drift.x, 0, drift.z)
	base_shadow.position = model.position + Vector3(.045, .008, .045)
	for i in range(foot_bones.size()):
		var foot := skeleton.to_global(skeleton.get_bone_global_pose(foot_bones[i]).origin)
		var shadow := foot_shadows[i]
		var weight := clampf((.28 - foot.y) / .19, 0, 1)
		shadow.position = Vector3(foot.x + .04, .011 + i * .001, foot.z + .03)
		var material := shadow.material_override as StandardMaterial3D
		material.albedo_color.a = weight * .57
		shadow.visible = weight > .03

func _draw() -> void:
	# Trails belong to the combat overlay. The model is rendered by the 3D camera.
	draw_dagger_trails(self)
