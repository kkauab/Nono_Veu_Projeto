extends SceneTree
func _initialize() -> void:_run.call_deferred()
func skeleton(n:Node) -> Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var found:=skeleton(child)
		if found:return found
	return null
func camera(n:Node) -> Camera3D:
	if n is Camera3D:return n
	for child in n.get_children():
		var found:=camera(child)
		if found:return found
	return null
func _run() -> void:
	var sheet:=Image.create(2048,1024,false,Image.FORMAT_RGBA8);sheet.fill(Color("14242b"))
	for version in range(2):
		var p=load("res://scripts/art/senu_quaternius_v%d/presentation.gd"%(version+2)).new()
		root.add_child(p);p.set_mode(1);p.viewport.size=Vector2i(512,512)
		var s:=skeleton(p.model);var cam:=camera(p.viewport)
		for i in range(4):
			p.pose_at("idle",0,[2,1,0,6][i])
			await process_frame
			var target:Vector3=s.global_transform*s.get_bone_global_pose(s.find_bone("Head")).origin+Vector3.UP*.13
			cam.size=.68;cam.position=target+Vector3(0,.20,2);cam.look_at(target)
			for frame in range(3):await process_frame
			await RenderingServer.frame_post_draw
			sheet.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,512,512),Vector2i(i*512,version*512))
		p.queue_free();await process_frame
	sheet.save_png("res://qa/senu_quaternius_v3/cabelo_antes_depois.png")
	print("HEAD_COMPARE_OK old top, new bottom; front/diagonal/profile/back")
	quit()
