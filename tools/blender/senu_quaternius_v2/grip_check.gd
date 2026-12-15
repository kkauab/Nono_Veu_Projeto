extends SceneTree
func _initialize() -> void:_run.call_deferred()
func skeleton(n:Node) -> Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var found:=skeleton(child)
		if found:return found
	return null
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v2/presentation.gd").new()
	root.add_child(p);p.set_mode(1);p.set_weapon(2)
	var s:=skeleton(p.model)
	var mounts:Dictionary={}
	for side in ["r","l"]:
		var hand:=s.get_bone_global_rest(s.find_bone("hand_"+side)).origin
		var forward:=(s.get_bone_global_rest(s.find_bone("middle_01_"+side)).origin-hand).normalized()
		var axis:=(s.get_bone_global_rest(s.find_bone("index_01_"+side)).origin-s.get_bone_global_rest(s.find_bone("pinky_01_"+side)).origin).normalized()
		if side=="l":axis=-axis
		var normal:=axis.cross(forward).normalized();forward=normal.cross(axis).normalized()
		mounts[side]=Transform3D(Basis(forward,normal,axis),hand+forward*.045-axis*.015)
	var report:Dictionary={}
	for action in ["spear_idle","spear_walk","spear_run","spear_light","spear_heavy","spear_power","spear_dodge"]:
		var max_error:=0.0
		for i in range(51):
			p.pose_at(action,float(p.specification.clips[action])*i/50,0)
			await process_frame
			var a:=s.get_bone_global_pose(s.find_bone("hand_r"))*s.get_bone_global_rest(s.find_bone("hand_r")).affine_inverse()*Transform3D(mounts.r)
			var b:=s.get_bone_global_pose(s.find_bone("hand_l"))*s.get_bone_global_rest(s.find_bone("hand_l")).affine_inverse()*Transform3D(mounts.l)
			var delta:=a.affine_inverse()*b.origin
			max_error=maxf(max_error,Vector2(delta.x,delta.y).length())
		report[action]=max_error
	var f:=FileAccess.open("res://qa/senu_quaternius_v2/grip.json",FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"))
	print("SPEAR_GRIP ",JSON.stringify(report))
	p.queue_free();await process_frame;quit()
