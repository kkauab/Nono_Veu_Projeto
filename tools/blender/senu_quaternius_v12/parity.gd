extends SceneTree
var failures:Array=[]
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	root.mode=Window.MODE_MINIMIZED
	var p=preload("res://scripts/art/senu_quaternius_v12/presentation.gd").new()
	root.add_child(p)
	var checks:=0
	for weapon in range(3):
		p.set_weapon(weapon)
		var actions:Array=["run","dodge",p.WEAPONS[weapon]+"_light",p.WEAPONS[weapon]+"_heavy",p.WEAPONS[weapon]+"_power"]
		if weapon==2:actions[0]="spear_run";actions[1]="spear_dodge"
		for action in actions:
			for view in range(8):
				var entries:Array=p.manifest[str(weapon)][action][str(view)]
				for id in [0,entries.size()/2,entries.size()-1]:
					var at:float=entries[id][0];p.set_mode(1);p.pose_at(action,at,view)
					await process_frame;RenderingServer.force_draw(false)
					var live:Image=p.viewport.get_texture().get_image()
					var support: Array = p.ground_contacts.duplicate()
					p.set_mode(2);p.pose_at(action,at,view)
					if support.size() != 2 or p.ground_contacts.size() != 2:
						failures.append(["support count", weapon, action, view, at])
					else:
						for foot in range(2):
							if support[foot].distance_to(p.ground_contacts[foot]) > .0001:
								failures.append(["support", weapon, action, view, at, foot])
					var baked := Image.create(p.TILE_SIZE.x, p.TILE_SIZE.y, false, Image.FORMAT_RGBA8)
					baked.blit_rect(p.atlas.get_image(), Rect2i(p.sprite.region_rect), Vector2i(p.sprite.offset + p.PIVOT))
					var different:=0
					for y in range(p.TILE_SIZE.y):
						for x in range(p.TILE_SIZE.x):
							var a:=live.get_pixel(x,y);var b:=baked.get_pixel(x,y)
							if absf(a.a-b.a)>.01 or (a.a>.1 and maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>.035):different+=1
					checks+=1
					if different>8:failures.append([weapon,action,view,at,different])
	var f:=FileAccess.open("res://qa/senu_quaternius_v12/live_baked_checks.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("LIVE_BAKED_PARITY ",checks," failures=",failures.size())
	p.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
