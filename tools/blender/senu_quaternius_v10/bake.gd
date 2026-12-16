extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	root.title="Preparando os sprites de Senu — a janela fecha ao terminar"
	root.mode=Window.MODE_MINIMIZED
	var p=preload("res://scripts/art/senu_quaternius_v10/presentation.gd").new()
	root.add_child(p);p.set_mode(1)
	var manifest:Dictionary={}
	var total:=0
	for weapon in range(3):
		p.set_weapon(weapon)
		var prefix:="spear_" if weapon==2 else ""
		var times:Dictionary={}
		for gait in ["idle","walk","run"]:
			times[prefix+gait]=[]
			for i in range(4 if gait=="idle" else 24):times[prefix+gait].append(float(i)/(4 if gait=="idle" else 24))
		for gait in ["walk","run"]:
			for i in range(8):times[prefix+"stop_%s_%02d"%[gait,i]]=[0.0,.04,.08,.13,.20]
		for action in [p.WEAPONS[weapon]+"_light",p.WEAPONS[weapon]+"_heavy",p.WEAPONS[weapon]+"_power","spear_dodge" if weapon==2 else "dodge","parry","hurt","death"]:
			var length:float=p.specification.clips[action]
			var count:=ceili(length*24) if action!="death" else 8
			var entries:Array=[]
			for i in range(count+1):entries.append(length*i/count)
			for contact in p.specification.contacts.get(action,[]):
				if not entries.has(float(contact)):entries.append(float(contact))
			for at in p.specification.get("presentation_keys",{}).get(action,[]):
				if not entries.has(float(at)):entries.append(float(at))
			entries.sort();times[action]=entries
		var count:=0
		for values in times.values():count+=values.size()*8
		var atlas:=Image.create(4096,ceili(float(count)/32)*128,false,Image.FORMAT_RGBA8)
		manifest[str(weapon)]={}
		var index:=0
		for action in times:
			manifest[str(weapon)][action]={}
			for direction in range(8):
				var frames:Array=[]
				for at in times[action]:
					p.pose_at(action,at,direction)
					await process_frame
					RenderingServer.force_draw(false)
					atlas.blit_rect(p.viewport.get_texture().get_image(),Rect2i(0,0,128,128),Vector2i(index%32*128,index/32*128))
					frames.append([at,index]);index+=1
				manifest[str(weapon)][action][str(direction)]=frames
		atlas.save_png("res://assets/models/senu_quaternius_v10/poses_%d.png"%weapon)
		total+=index
		print("BAKE_WEAPON ",weapon," ",index," frames ",atlas.get_size())
	var f:=FileAccess.open("res://assets/models/senu_quaternius_v10/poses.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest,"\t"))
	print("BAKE_ALL_OK ",total)
	p.queue_free();await process_frame;quit()
