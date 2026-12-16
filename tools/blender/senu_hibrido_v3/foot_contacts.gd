extends SceneTree
func _initialize() -> void: _run.call_deferred()
func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var found := find_skeleton(child)
		if found:return found
	return null
func _run() -> void:
	var p = preload("res://scripts/art/senu_hibrido_v3/presentation.gd").new()
	root.add_child(p)
	p.set_mode(1)
	await process_frame
	var skeleton := find_skeleton(p.model)
	var camera: Camera3D = p.viewport.get_camera_3d()
	var report: Array=[]
	var failures: Array=[]
	for gait in ["walk","run"]:
		var support:float=.62 if gait=="walk" else .42
		var stride:float=35.2 if gait=="walk" else 52.8
		for view in range(2):
			for leg in range(2):
				var bone := skeleton.find_bone("foot.L" if leg==0 else "foot.R")
				var start := Vector2.ZERO
				var max_drift := 0.0
				var heading := Vector2.RIGHT if view==0 else Vector2(1,1).normalized()
				for i in range(24):
					var elapsed := support*.95*float(i)/23.0
					var phase := fposmod(elapsed+float(leg)*.5,1.0)
					p.pose_at(gait,phase,view)
					await process_frame
					var foot := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
					var screen := camera.unproject_position(foot)
					screen += Vector2(heading.x,heading.y*.7)*stride*elapsed
					if i==0:start=screen
					max_drift=maxf(max_drift,screen.distance_to(start))
				report.append({"gait":gait,"view":view,"foot":leg,"support_drift_px":max_drift,"samples":24})
				# One native world pixel is the visible raster increment. Keep the
				# measured fraction in the report; do not claim perfectly fixed feet.
				if max_drift>1.0:failures.append([view,leg,max_drift])
	var f:=FileAccess.open("res://qa/senu_hibrido_v3/foot_contacts.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"measurement":"bone ankle during support, camera projection plus real run stride; before pixel quantization","limit_native_px":1.0,"results":report,"failures":failures},"\t"))
	print("FOOT_CONTACTS ",report," failures=",failures)
	p.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
