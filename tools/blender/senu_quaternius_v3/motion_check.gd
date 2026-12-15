extends SceneTree
var checks:=0
var failures:Array=[]
func _initialize() -> void:_run.call_deferred()
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:failures.append(message);push_error(message)
func skeleton(n:Node) -> Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var found:=skeleton(child)
		if found:return found
	return null
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v3/presentation.gd").new()
	var old=preload("res://scripts/art/senu_quaternius_v2/presentation.gd").new()
	root.add_child(p);root.add_child(old);p.set_mode(1);old.set_mode(1)
	var s:=skeleton(p.model);var previous:=skeleton(old.model)
	check(s.get_bone_count()==77,"65 body bones plus 12 cape segments")
	var stats:Dictionary={}
	for action in p.specification.clips:
		var length:float=p.specification.clips[action]
		var max_position:=0.0;var max_angle:=0.0
		for at in [0.0,length*.25,length*.5,length*.75,length]:
			p.pose_at(action,at,0);old.pose_at(action,at,0);await process_frame
			for name in p.specification.unchanged_body_bones:
				var a:=s.get_bone_global_pose(s.find_bone(name));var b:=previous.get_bone_global_pose(previous.find_bone(name))
				max_position=maxf(max_position,a.origin.distance_to(b.origin))
				max_angle=maxf(max_angle,a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
		check(max_position<.002 and max_angle<.004,action+": body and grip retained")
		stats[action]={"position_difference":max_position,"angle_difference_rad":max_angle}
	var ranges:Dictionary={}
	for action in ["walk","run"]:
		var angles:Array=[]
		var initial:Quaternion
		var min_pos:=Vector3(INF,INF,INF);var max_pos:=Vector3(-INF,-INF,-INF)
		for i in range(25):
			p.pose_at(action,i/24.0,0);await process_frame
			var upper:=s.get_bone_global_pose(s.find_bone("cape_1_0"))
			var lower:=s.get_bone_global_pose(s.find_bone("cape_1_3"))
			var relative:=upper.basis.get_rotation_quaternion().inverse()*lower.basis.get_rotation_quaternion()
			if i==0:initial=relative
			angles.append(rad_to_deg(relative.angle_to(initial)))
			min_pos=min_pos.min(lower.origin);max_pos=max_pos.max(lower.origin)
		var maximum:float=angles.max()
		check(maximum>2,action+": cape bends between upper and lower segments")
		ranges[action]={"relative_bend_range_deg":maximum,"lower_joint_span":str(max_pos-min_pos)}
	var cropped:Array=[]
	for weapon in range(3):
		p.set_weapon(weapon)
		for action in ["spear_run" if weapon==2 else "run","spear_dodge" if weapon==2 else "dodge",p.WEAPONS[weapon]+"_light",p.WEAPONS[weapon]+"_heavy",p.WEAPONS[weapon]+"_power"]:
			for direction in range(8):
				for fraction in [0.0,.25,.5,.75,1.0]:
					p.pose_at(action,float(p.specification.clips[action])*fraction,direction)
					await process_frame;await RenderingServer.frame_post_draw
					var used:Rect2i=p.viewport.get_texture().get_image().get_used_rect()
					var fits:=used.position.x>0 and used.position.y>0 and used.end.x<128 and used.end.y<128
					check(fits,"uncropped %d/%s/%d/%.2f"%[weapon,action,direction,fraction])
					if not fits:cropped.append([weapon,action,direction,fraction,str(used)])
	var f:=FileAccess.open("res://qa/senu_quaternius_v3/motion_checks.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"body_comparison":stats,"cloth_bending":ranges,"cropped":cropped},"\t"))
	print("CAPE_HAIR_MOTION ",checks," failures=",failures)
	p.queue_free();old.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
