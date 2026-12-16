extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	root.title="Preparando os sprites de Senu — a janela fecha ao terminar"
	root.mode=Window.MODE_MINIMIZED
	var p=preload("res://scripts/art/senu_quaternius_v12/presentation.gd").new()
	root.add_child(p);p.set_mode(1)
	var manifest:Dictionary={}
	var total:=0
	var bounds := Rect2i()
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
		const ATLAS_WIDTH := 2048
		var placed: Array[Image] = []
		var positions: Array[Vector2i] = []
		var cursor := Vector2i.ZERO
		var shelf_height := 0
		manifest[str(weapon)] = {}
		for action in times:
			manifest[str(weapon)][action]={}
			for direction in range(8):
				var frames:Array=[]
				for at in times[action]:
					p.pose_at(action,at,direction)
					await process_frame
					RenderingServer.force_draw(false)
					var cel: Image = p.viewport.get_texture().get_image()
					var visible: Rect2i = cel.get_used_rect()
					if not visible.has_area() or not Rect2i(Vector2i.ONE, p.TILE_SIZE - Vector2i(2, 2)).encloses(visible):
						push_error("Sprite outside the safe area: %s / %s / %s / %s" % [action, direction, at, visible])
						quit(1)
						return
					bounds = visible if not bounds.has_area() else bounds.merge(visible)
					# Pack only opaque bounds while retaining each cel's foot offset.
					var padded: Vector2i = visible.size + Vector2i(2, 2)
					if cursor.x + padded.x > ATLAS_WIDTH:
						cursor = Vector2i(0, cursor.y + shelf_height)
						shelf_height = 0
					var location := cursor + Vector2i.ONE
					positions.append(location)
					placed.append(cel.get_region(visible))
					var support := []
					for foot: Vector3 in p.ground_contacts:
						support.append([int(foot.x), int(foot.y), foot.z])
					frames.append([at, [location.x, location.y, visible.size.x, visible.size.y], [visible.position.x, visible.position.y], support])
					cursor.x += padded.x
					shelf_height = maxi(shelf_height, padded.y)
				manifest[str(weapon)][action][str(direction)]=frames
		var atlas := Image.create(ATLAS_WIDTH, cursor.y + shelf_height, false, Image.FORMAT_RGBA8)
		for i in range(placed.size()):
			atlas.blit_rect(placed[i], Rect2i(Vector2i.ZERO, placed[i].get_size()), positions[i])
		if atlas.save_png("res://assets/models/senu_quaternius_v12/poses_%d.png" % weapon) != OK:
			quit(1)
			return
		total += placed.size()
		print("BAKE_WEAPON ", weapon, " ", placed.size(), " frames ", atlas.get_size())
	var f:=FileAccess.open("res://assets/models/senu_quaternius_v12/poses.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest,"\t"))
	print("BAKE_ALL_OK ", total, " bounds ", bounds)
	p.queue_free();await process_frame;quit()

