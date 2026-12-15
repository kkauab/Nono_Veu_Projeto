extends RefCounted
## Tailored rigid pieces are attached in bind pose and follow the skinned rig.
const Geometry = preload("res://scripts/art/arena_3d/geometry.gd")
const BODY := ["Male_Ranger_Arms", "Male_Ranger_Body", "Male_Ranger_Body_Belt_1",
	"Male_Ranger_Feet_Boots", "Male_Ranger_Legs", "Ranger_Head_Eyebrows",
	"Ranger_Head_Eyes", "Ranger_Head_SuperHero_Male", "Weapon_Spear_wood_shaft"]
var rig: Node3D
var skeleton: Skeleton3D
var plates := Geometry.pigment("8e7660", .08)
var edge := Geometry.pigment("d2aa65", .09)
var patina := Geometry.pigment("4b6260", .10)
var leather := Geometry.pigment("472c29", .14)
var dyed := Geometry.pigment("963c30", .13)

func build(model: Node3D, bones: Skeleton3D) -> void:
	rig = model
	skeleton = bones
	var canvas := Geometry.pigment("b39a73", .12)
	var cloth := Geometry.pigment("65504a", .12)
	for mesh: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		mesh.visible = str(mesh.name) in BODY
		var paint: ShaderMaterial
		match str(mesh.name):
			"Male_Ranger_Body": paint = canvas
			"Male_Ranger_Legs": paint = cloth
			"Male_Ranger_Feet_Boots", "Male_Ranger_Body_Belt_1": paint = leather
		if paint:
			for surface in range(mesh.mesh.get_surface_count()):
				mesh.set_surface_override_material(surface, paint)
	_helmet()
	_armor()
	_spear()

func _at_bone(bone_name: String) -> Node3D:
	var bone := skeleton.find_bone(bone_name)
	assert(bone >= 0)
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone_name
	skeleton.add_child(attachment)
	# Equipment uses the same coordinates as the original mesh in bind pose.
	var rest := skeleton.global_transform * skeleton.get_bone_global_rest(bone)
	var frame := Node3D.new()
	attachment.add_child(frame)
	frame.transform = rest.affine_inverse() * rig.global_transform
	return frame

func _helmet() -> void:
	var head := _at_bone("Head")
	Geometry.oval(head, Vector3(0, 2.012, -.019), Vector3(.265, .224, .292), patina)
	Geometry.cylinder(head, Vector3(0, 1.999, -.014), .039, .149, .14, edge)
	Geometry.slab(head, Vector3(0, 1.93, .124), Vector3(.214, .055, .056), plates, .012)
	for side in [-1, 1]:
		var guard := Geometry.slab(head, Vector3(side * .093, 1.897, .085), Vector3(.058, .122, .094), plates, .012)
		guard.rotation.z = side * .13
	Geometry.slab(head, Vector3(0, 2.102, -.024), Vector3(.055, .078, .205), leather, .012)
	Geometry.oval(head, Vector3(0, 2.147, -.047), Vector3(.102, .163, .272), dyed)
	Geometry.box(head, Vector3(0, 1.966, .134), Vector3(.038, .077, .036), edge)

func _armor() -> void:
	var chest := _at_bone("spine_03")
	Geometry.slab(chest, Vector3(0, 1.563, .009), Vector3(.409, .36, .296), patina, .052, 1.08)
	for i in range(3):
		var y := 1.433 + .105 * i
		Geometry.slab(chest, Vector3(0, y, .151), Vector3(.34 + i * .024, .093, .088), plates, .023)
		for side in [-1, 1]:
			Geometry.box(chest, Vector3(side * .092, y + .012, .199), Vector3(.038, .037, .014), edge)
	for side in [-1, 1]:
		var suffix := "l" if side > 0 else "r"
		var shoulder := _at_bone("upperarm_" + suffix)
		Geometry.oval(shoulder, Vector3(side * .252, 1.691, -.028), Vector3(.255, .148, .228), patina)
		Geometry.oval(shoulder, Vector3(side * .255, 1.736, -.025), Vector3(.208, .101, .198), plates)
		var wrist := _at_bone("lowerarm_" + suffix)
		Geometry.oval(wrist, Vector3(side * .606, 1.633, -.073), Vector3(.25, .157, .156), leather)
		Geometry.slab(wrist, Vector3(side * .633, 1.688, -.070), Vector3(.139, .046, .114), edge, .014)
		var shin := _at_bone("calf_" + suffix)
		Geometry.oval(shin, Vector3(side * .107, .39, .054), Vector3(.155, .304, .115), plates)
		Geometry.box(shin, Vector3(side * .108, .41, .114), Vector3(.045, .206, .025), edge)
	var belt := _at_bone("pelvis")
	Geometry.slab(belt, Vector3(0, 1.24, .146), Vector3(.258, .227, .067), dyed, .024, .88)
	Geometry.slab(belt, Vector3(0, 1.346, .186), Vector3(.09, .075, .032), edge, .012)

func _spear() -> void:
	var hand := _at_bone("hand_r")
	# Same grip and shaft axis as the long-weapon animations, with a leaf tip.
	var start := Vector3(-1.200, 1.626, 1.364)
	var axis := Vector3(-.256, -.006, .967).normalized()
	var collar := Geometry.cylinder(hand, start - axis * .035, .16, .049, .058, edge)
	collar.basis = Basis(Quaternion(Vector3.UP, axis))
	var point := Geometry.cylinder(hand, start + axis * .235, .48, .102, 0.0, plates, 4)
	point.basis = Basis(Quaternion(Vector3.UP, axis)).scaled(Vector3(1, .48, 1))
	var root_tip := Geometry.cylinder(hand, start + axis * .016, .11, .038, .10, edge, 4)
	root_tip.basis = Basis(Quaternion(Vector3.UP, axis)).scaled(Vector3(1, .52, 1))
