extends SceneTree
var checks:=0
var failures:Array=[]
func _initialize() -> void:_run.call_deferred()
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:failures.append(message);push_error(message)
func release() -> void:
	for action in ["move_left","move_right","move_up","move_down","sprint"]:Input.action_release(action)
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_quaternius_v12/demo.tscn").instantiate()
	root.add_child(demo);await process_frame;demo.toggle_effects()
	if DisplayServer.get_name() != "headless": RenderingServer.force_draw(false)
	var player=demo.player;var p=player.presentation
	check(p.atlases.size()==3,"three baked equipment atlases")
	for mode in ([] if "--atlas-only" in OS.get_cmdline_user_args() else range(3)):
		demo.set_mode(mode)
		for weapon in range(3):
			player.cancel_actions();check(player.equip_weapon(weapon),"equip during A/B/C")
			for direction in range(8):
				var aim:=Vector2.from_angle(direction*PI/4)
				for sprint in [false,true]:
					release();player.position=Vector2(300,250)
					if aim.x>.2:Input.action_press("move_right")
					if aim.x<-.2:Input.action_press("move_left")
					if aim.y>.2:Input.action_press("move_down")
					if aim.y<-.2:Input.action_press("move_up")
					if sprint:Input.action_press("sprint")
					for i in range(3):await physics_frame
					check(p.direction==direction,"walk/run controller heading %d/%d/%d"%[mode,weapon,direction])
					check(player.is_sprinting==sprint,"Shift state matches actual sprint")
					check(p.clip==("spear_" if weapon==2 else "")+("run" if sprint else "walk"),"walk/run clip follows physics")
					if mode==2:check(p.sprite.region_rect.has_area(),"sprite frame selected")
			release();player.cancel_actions()
			for spec in [[KEY_J,"light"],[KEY_F,"heavy"],[KEY_Q,"power"]]:
				player.cancel_actions();player._power_cooldowns[weapon]=0;player.facing=Vector2.RIGHT
				var event:=InputEventKey.new();event.physical_keycode=spec[0];event.pressed=true;root.push_input(event)
				await physics_frame
				check(p.clip==p.WEAPONS[weapon]+"_"+spec[1],"actual J/F/Q input selects action")
				event.pressed=false;root.push_input(event)
	# Baked views must include every weapon/action/heading and exact contact times.
	for weapon in range(3):
		p.set_weapon(weapon);p.set_mode(2)
		for action in p.manifest[str(weapon)]:
			check(p.manifest[str(weapon)][action].size()==8,"eight baked views per action")
			for direction in range(8):
				p.pose_at(action,0,direction)
				check(p.sprite.region_rect.end.x<=p.atlas.get_width() and p.sprite.region_rect.end.y<=p.atlas.get_height(),"runtime sprite region fits texture")
				var frames:Array=p.manifest[str(weapon)][action][str(direction)]
				for contact in p.specification.contacts.get(action,[]):
					check(frames.any(func(f):return absf(f[0]-contact)<.00001),"contact present in atlas")
	var f:=FileAccess.open("res://qa/senu_quaternius_v12/input_and_atlas.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("SENU_INPUT_ATLAS_TEST ",checks," failures=",failures)
	release();demo.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
