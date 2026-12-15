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
	var p=preload("res://scripts/art/senu_quaternius_v2/presentation.gd").new()
	var old=preload("res://scripts/art/quaternius_fantasy_v1/presentation.gd").new()
	root.add_child(p);root.add_child(old);p.set_mode(1);old.set_mode(1)
	var s:=skeleton(p.model);var previous:=skeleton(old.model)
	check(s.get_bone_count()==67,"approved humanoid plus two cape bones")
	var stats:Dictionary={}
	for gait in ["idle","walk","run"]:
		var max_position:=0.0;var max_angle:=0.0
		for i in range(25):
			p.pose_at(gait,i/24.0,0);old.pose_at(gait,i/24.0,0)
			await process_frame
			for bone in range(previous.get_bone_count()):
				var name:=previous.get_bone_name(bone)
				var a:=s.get_bone_global_pose(s.find_bone(name));var b:=previous.get_bone_global_pose(bone)
				max_position=maxf(max_position,a.origin.distance_to(b.origin))
				max_angle=maxf(max_angle,a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
		check(max_position<.002 and max_angle<.004,gait+": approved body motion retained")
		stats[gait]={"position_difference":max_position,"angle_difference_rad":max_angle}
	var yaws:Array=[]
	for direction in range(8):
		p.pose_at("idle",0,direction);yaws.append(p.model.rotation.y)
	check(yaws.size()==8 and yaws.duplicate().size()==8,"eight camera headings")
	for i in range(8):
		for j in range(i):check(absf(angle_difference(yaws[i],yaws[j]))>.5,"headings distinct %d/%d"%[i,j])
	for weapon in range(3):
		p.set_weapon(weapon)
		var visible:=0
		for node in p._weapons:
			if node.visible:
				visible+=1
				check(str(node.name).begins_with(["Weapon_Khopesh_","Weapon_Daggers_","Weapon_Spear_"][weapon]),"only equipped geometry visible")
		check(visible>0,"equipped mesh visible")
	# Every action/view is sampled, and the whole actor must fit its 128px cell.
	var bounds:Array=[]
	for weapon in range(3):
		p.set_weapon(weapon)
		for action in ["spear_run" if weapon==2 else "run","spear_dodge" if weapon==2 else "dodge",p.WEAPONS[weapon]+"_light",p.WEAPONS[weapon]+"_heavy",p.WEAPONS[weapon]+"_power"]:
			var length:float=p.specification.clips[action]
			for direction in range(8):
				for fraction in [0.0,.25,.5,.75,1.0]:
					p.pose_at(action,minf(length-.00001,length*fraction),direction)
					await process_frame;await RenderingServer.frame_post_draw
					var im:Image=p.viewport.get_texture().get_image();var used:=im.get_used_rect()
					check(not used.has_area() or (used.position.x>0 and used.position.y>0 and used.end.x<128 and used.end.y<128),"uncropped %d/%s/%d/%.2f"%[weapon,action,direction,fraction])
					if used.position.x<=0 or used.position.y<=0 or used.end.x>=128 or used.end.y>=128:bounds.append([weapon,action,direction,fraction,str(used)])
	var f:=FileAccess.open("res://qa/senu_quaternius_v2/motion_checks.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"approved_motion":stats,"cropped_frames":bounds},"\t"))
	print("SENU_MOTION_TEST ",checks," failures=",failures)
	p.queue_free();old.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
