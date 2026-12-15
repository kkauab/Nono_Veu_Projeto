extends SceneTree
## Measure the imported rig and rendered upper body, not authoring formulas.
var checks:=0
var failures:Array=[]
func _initialize() -> void: _run.call_deferred()
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:failures.append(message);push_error(message)
func find_skeleton(n:Node) -> Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var found:=find_skeleton(child)
		if found:return found
	return null
func _run() -> void:
	var p=preload("res://scripts/art/senu_hibrido_v3/presentation.gd").new()
	root.add_child(p);p.set_mode(1)
	await process_frame
	var skeleton:=find_skeleton(p.model)
	var stats:Dictionary={}
	for gait in ["walk","run"]:
		var angles:Dictionary={};var initial:Dictionary={}
		var hands:Dictionary={"hand.L":[],"hand.R":[]}
		var first_pixels:Image
		var changed:=0
		for i in range(25):
			p.pose_at(gait,float(i)/24,1)
			await process_frame
			await RenderingServer.frame_post_draw
			for name in ["pelvis","spine","head","cape","cape_tip.L","cape_tip.R"]:
				var pose:=skeleton.get_bone_global_pose(skeleton.find_bone(name))
				var q:=pose.basis.get_rotation_quaternion()
				if i==0:initial[name]=q;angles[name]=0.0
				angles[name]=maxf(float(angles[name]),rad_to_deg(q.angle_to(initial[name])))
			for name in hands:
				hands[name].append(skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin)
			var im:Image=p.viewport.get_texture().get_image().get_region(Rect2i(50,59,30,25))
			if i==0:first_pixels=im
			else:
				var count:=0
				for y in range(25):
					for x in range(30):
						if first_pixels.get_pixel(x,y)!=im.get_pixel(x,y):count+=1
				changed=maxi(changed,count)
		check(float(angles.spine)>10,gait+": torso rotates visibly")
		check(float(angles.pelvis)>8,gait+": pelvis transfers weight")
		check(float(angles.head)<float(angles.spine)*.6,gait+": head steadier than chest")
		check(float(angles.cape)>8,gait+": cape follows body")
		check(changed>35,gait+": upper pixels actually change")
		var ranges:Dictionary={}
		for name in hands:
			var low:=INF;var high:float=-INF
			for pos:Vector3 in hands[name]:low=minf(low,pos.z);high=maxf(high,pos.z)
			ranges[name]=high-low
			check(high-low>.20,gait+": arm swings "+name)
		stats[gait]={"angular_range_deg":angles,"hand_forward_range":ranges,"changed_upper_pixels":changed}
	var old=preload("res://scripts/art/senu_hibrido_v2/presentation.gd").new()
	root.add_child(old);old.set_mode(1)
	await process_frame
	var old_skeleton:=find_skeleton(old.model)
	for attack in ["attack_light","attack_heavy"]:
		var max_pos:=0.0;var max_angle:=0.0
		for at in [0.0,.06,.12,.24,.40]:
			p.pose_at(attack,at,0);old.pose_at(attack,at,0)
			await process_frame
			for i in range(old_skeleton.get_bone_count()):
				var name:=old_skeleton.get_bone_name(i)
				var a:=old_skeleton.get_bone_global_pose(i)
				var b:=skeleton.get_bone_global_pose(skeleton.find_bone(name))
				max_pos=maxf(max_pos,a.origin.distance_to(b.origin))
				max_angle=maxf(max_angle,a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
		check(max_pos<.001 and max_angle<.002,attack+": old poses preserved")
		stats[attack]={"position_difference":max_pos,"angle_difference_rad":max_angle}
	var f:=FileAccess.open("res://qa/senu_hibrido_v3/motion_checks.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"measurements":stats},"\t"))
	print("WHOLE_BODY_CHECKS ",checks," failures=",failures," ",JSON.stringify(stats))
	p.queue_free();old.queue_free();await process_frame
	quit(0 if failures.is_empty() else 1)
