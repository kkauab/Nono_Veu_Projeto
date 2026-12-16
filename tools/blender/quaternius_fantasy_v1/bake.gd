extends SceneTree
## Bake from the actual Compatibility viewport: same camera/materials as B.
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var p = preload("res://scripts/art/quaternius_fantasy_v1/presentation.gd").new()
	root.add_child(p)
	p.set_mode(1)
	await process_frame
	print("ANIMATIONS ",p.animator.get_animation_list())
	var times := {"idle":[0.0,.25,.5,.75],"walk":[],"run":[],"stop":[0.0,.04,.08,.12],"attack_light":[0.0,.03,.06,.09,.11,.12,.15,.18,.22,.27,.33,.39,.43],"attack_heavy":[0.0,.04,.08,.12,.16,.20,.23,.24,.28,.32,.38,.44,.52,.60,.68,.75]}
	for i in range(24):
		times.walk.append(float(i)/24.0)
		times.run.append(float(i)/24.0)
	for gait in ["walk","run"]:
		for i in range(16):times["stop_%s_%02d"%[gait,i]]=[0.0,.025,.05,.075,.10,.13,.16,.20]
	var count := 0
	for entries in times.values():count+=entries.size()*2
	var atlas := Image.create(2048,ceili(float(count)/16)*128,false,Image.FORMAT_RGBA8)
	var sheet := Image.create(128*8,128*4,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("17252b"))
	var manifest := {}
	var index := 0
	var evidence := 0
	for clip in times:
		manifest[clip] = {}
		for direction in range(2):
			var entries: Array = []
			for at in times[clip]:
				p.pose_at(clip,at,direction)
				await process_frame
				await RenderingServer.frame_post_draw
				var im: Image = p.viewport.get_texture().get_image()
				atlas.blit_rect(im,Rect2i(0,0,128,128),Vector2i(index%16*128,index/16*128))
				entries.append([at,index])
				if (clip=="idle" and at==0) or (clip=="run" and at in [0.0,.25,.5,.75]) or (clip=="attack_light" and at in [.06,.12,.22]) or (clip=="attack_heavy" and at in [.12,.24,.38]):
					sheet.blend_rect(im,Rect2i(0,0,128,128),Vector2i(evidence%8*128,evidence/8*128))
					evidence+=1
				index+=1
			manifest[clip][str(direction)] = entries
	atlas.save_png("res://assets/models/quaternius_fantasy_v1/poses.png")
	sheet.save_png("res://qa/quaternius_fantasy_v1/pose_sheet.png")
	var f := FileAccess.open("res://assets/models/quaternius_fantasy_v1/poses.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest,"\t"))
	print("BAKE_OK ",index," frames")
	p.queue_free()
	await process_frame
	quit()
