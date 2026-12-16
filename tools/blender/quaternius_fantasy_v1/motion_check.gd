extends SceneTree
## Check the imported asset itself, including actual visible upper-body motion.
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
	var p=preload("res://scripts/art/quaternius_fantasy_v1/presentation.gd").new()
	root.add_child(p);p.set_mode(1)
	await process_frame
	var skeleton:=find_skeleton(p.model)
	check(skeleton.get_bone_count()==65,"complete imported humanoid rig")
	var stats:Dictionary={}
	for gait in ["walk","run"]:
		var angles:Dictionary={};var initial:Dictionary={}
		var hands:Dictionary={"hand_l":[],"hand_r":[]}
		var first_pixels:Image
		var changed:=0
		for i in range(25):
			p.pose_at(gait,float(i)/24,1)
			await process_frame
			await RenderingServer.frame_post_draw
			for name in ["pelvis","spine_03","Head"]:
				var pose:=skeleton.get_bone_global_pose(skeleton.find_bone(name))
				var q:=pose.basis.get_rotation_quaternion()
				if i==0:initial[name]=q;angles[name]=0.0
				angles[name]=maxf(float(angles[name]),rad_to_deg(q.angle_to(initial[name])))
			for name in hands:
				hands[name].append(skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin)
			var im:Image=p.viewport.get_texture().get_image().get_region(Rect2i(42,52,44,34))
			if i==0:first_pixels=im
			else:
				var count:=0
				for y in range(im.get_height()):
					for x in range(im.get_width()):
						if first_pixels.get_pixel(x,y)!=im.get_pixel(x,y):count+=1
				changed=maxi(changed,count)
		check(float(angles.spine_03)>3,gait+": torso participates")
		check(float(angles.pelvis)>3,gait+": pelvis participates")
		check(changed>35,gait+": upper body visibly changes")
		var ranges:Dictionary={}
		for name in hands:
			var low:=INF;var high:float=-INF
			for pos:Vector3 in hands[name]:low=minf(low,pos.z);high=maxf(high,pos.z)
			ranges[name]=high-low
			check(high-low>.1,gait+": arm swings "+name)
		stats[gait]={"angular_range_deg":angles,"hand_forward_range":ranges,"changed_upper_pixels":changed}
	p.pose_at("attack_light",.12,0)
	await process_frame
	var contact:=skeleton.get_bone_global_pose(skeleton.find_bone("hand_r"))
	p.pose_at("attack_heavy",.24,0)
	await process_frame
	var difference:=contact.origin.distance_to(skeleton.get_bone_global_pose(skeleton.find_bone("hand_r")).origin)
	check(difference<.001,"light/heavy sample same source contact pose at game hit events")
	stats["contact_hand_difference"]=difference
	var f:=FileAccess.open("res://qa/quaternius_fantasy_v1/motion_checks.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"measurements":stats},"\t"))
	print("RANGER_BODY_CHECKS ",checks," failures=",failures," ",JSON.stringify(stats))
	p.queue_free();await process_frame
	quit(0 if failures.is_empty() else 1)
