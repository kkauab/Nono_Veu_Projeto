extends SceneTree
func _initialize() -> void:_run.call_deferred()
func meshes(n:Node,out:Array) -> void:
	if n is MeshInstance3D:out.append(n)
	for c in n.get_children():meshes(c,out)
func _run() -> void:
	var p=preload("res://scripts/art/senu_quaternius_v6/presentation.gd").new();root.add_child(p);p.set_mode(1)
	p.viewport.size=Vector2i(512,512);p.pose_at("idle",0,0)
	var all:Array=[];meshes(p.model,all)
	for n in all:n.visible=n==p.cloth_mesh
	var arrays:Array=p.cloth_mesh.mesh.surface_get_arrays(0);var ids:Dictionary={}
	for uv:Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:ids[clampi(int(uv.x*425),0,424)]=true
	print("RENDER_UV2 ",ids.size()," range ",arrays[Mesh.ARRAY_TEX_UV2][0]," ",arrays[Mesh.ARRAY_TEX_UV2][-1]," cape transform ",p.cloth_mesh.global_transform)
	var sheet:=Image.create(2048,512,false,Image.FORMAT_RGBA8);sheet.fill(Color("14242b"))
	for i in range(4):
		p.pose_at("idle",0,[0,1,2,7][i])
		for f in range(3):await process_frame
		await RenderingServer.frame_post_draw
		sheet.blend_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,512,512),Vector2i(i*512,0))
	sheet.save_png("res://qa/senu_quaternius_v6/capa_isolada.png")
	p.queue_free();await process_frame;quit()
