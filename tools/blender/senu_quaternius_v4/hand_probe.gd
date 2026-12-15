extends SceneTree
func _initialize() -> void:_run.call_deferred()
func skeleton(n:Node) -> Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var found:=skeleton(child)
		if found:return found
	return null
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v4/presentation.gd").new();root.add_child(p);p.set_mode(1)
	var s:=skeleton(p.model);var last:Dictionary={};var rows:Array=[]
	for i in range(30):
		p.pose_at("daggers_light",i*.01,0);await process_frame
		for side in ["r","l"]:
			var pos:=s.get_bone_global_pose(s.find_bone("hand_"+side)).origin
			var step:float=pos.distance_to(last[side]) if last.has(side) else 0
			rows.append({"t":i*.01,"side":side,"step":step,"pos":str(pos)})
			last[side]=pos
	rows.sort_custom(func(a,b):return a.step>b.step)
	var f:=FileAccess.open("res://qa/senu_quaternius_v4/hand_probe.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows,"\t"))
	print("LARGEST_HAND_STEPS ",rows.slice(0,8))
	p.queue_free();await process_frame;quit()
