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
	var p=preload("res://scripts/art/senu_quaternius_v4/presentation.gd").new()
	var old=preload("res://scripts/art/senu_quaternius_v3/presentation.gd").new()
	root.add_child(p);root.add_child(old);p.set_mode(1);old.set_mode(1);p.set_weapon(1)
	var s:=skeleton(p.model);var previous:=skeleton(old.model)
	check(s.get_bone_count()==77,"same humanoid and flexible cape rig")
	for column in range(3):check(s.get_bone_parent(s.find_bone("cape_%d_0"%column))==s.find_bone("clavicle_l"),"cape attached to left shoulder")
	var stats:Dictionary={}
	for action in p.specification.clips:
		if action in ["daggers_light","daggers_heavy"]:continue
		var length:float=p.specification.clips[action];var pos:=0.0;var angle:=0.0
		for t in [0.0,length*.25,length*.5,length*.75,length]:
			p.pose_at(action,t,0);old.pose_at(action,t,0);await process_frame
			for name in p.specification.unchanged_body_bones:
				var a:=s.get_bone_global_pose(s.find_bone(name));var b:=previous.get_bone_global_pose(previous.find_bone(name))
				pos=maxf(pos,a.origin.distance_to(b.origin));angle=maxf(angle,a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
		check(pos<.002 and angle<.004,action+": body preserved")
		stats[action]={"position":pos,"angle_rad":angle}
	var mounts:Dictionary={}
	for side in ["r","l"]:
		var hand:=s.get_bone_global_rest(s.find_bone("hand_"+side)).origin
		var forward:=(s.get_bone_global_rest(s.find_bone("middle_01_"+side)).origin-hand).normalized()
		var axis:=(s.get_bone_global_rest(s.find_bone("index_01_"+side)).origin-s.get_bone_global_rest(s.find_bone("pinky_01_"+side)).origin).normalized()
		if side=="l":axis=-axis
		var normal:=axis.cross(forward).normalized();forward=normal.cross(axis).normalized()
		mounts[side]=Transform3D(Basis(forward,normal,axis),hand+forward*.045-axis*.015)
	var tip_samples:Dictionary={}
	for at in [.025,.075,.095,.115,.17,.19]:
		p.pose_at("daggers_light",at,2);await process_frame
		var row:Dictionary={}
		for side in ["r","l"]:
			var frame:=s.get_bone_global_pose(s.find_bone("hand_"+side))*s.get_bone_global_rest(s.find_bone("hand_"+side)).affine_inverse()*Transform3D(mounts[side])
			row[side]=frame*Vector3(0,0,.45)
		tip_samples[str(at)]=row
	check(tip_samples[str(.075)].r.z-tip_samples[str(.025)].r.z>.25,"right blade has its own forward cut")
	check(tip_samples[str(.17)].l.z-tip_samples[str(.115)].l.z>.25,"left blade has its own second cut")
	check(tip_samples[str(.075)].r.distance_to(tip_samples[str(.17)].r)>.10,"right hand recovers as left strikes")
	var jump:=0.0;var last:Dictionary={}
	for i in range(30):
		p.pose_at("daggers_light",i*.01,0);await process_frame
		for side in ["r","l"]:
			var v:=s.get_bone_global_pose(s.find_bone("hand_"+side)).origin
			if last.has(side):jump=maxf(jump,v.distance_to(last[side]))
			last[side]=v
	check(jump<.18,"no whole-pose flip between the two cuts")
	var cropped:Array=[]
	for weapon in range(3):
		p.set_weapon(weapon)
		for action in ["spear_run" if weapon==2 else "run","spear_dodge" if weapon==2 else "dodge",p.WEAPONS[weapon]+"_light",p.WEAPONS[weapon]+"_heavy",p.WEAPONS[weapon]+"_power"]:
			for direction in range(8):
				for fraction in [0.0,.25,.5,.75,1.0]:
					p.pose_at(action,float(p.specification.clips[action])*fraction,direction)
					await process_frame;await RenderingServer.frame_post_draw
					var used:Rect2i=p.viewport.get_texture().get_image().get_used_rect()
					var fits:bool=used.position.x>0 and used.position.y>0 and used.end.x<128 and used.end.y<128
					check(fits,"uncropped %d/%s/%d"%[weapon,action,direction])
					if not fits:cropped.append([weapon,action,direction,fraction,str(used)])
	var f:=FileAccess.open("res://qa/senu_quaternius_v4/motion_checks.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"preserved_body":stats,"largest_hand_step":jump,"tip_samples":tip_samples,"cropped":cropped},"\t"))
	print("SHOULDER_DAGGER_MOTION ",checks," failures=",failures)
	p.queue_free();old.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
