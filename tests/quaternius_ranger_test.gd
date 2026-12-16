extends SceneTree
## Real inherited combat, isolated scene; no save store is ever instantiated.
var checks := 0
var failures: Array[String] = []
func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message);push_error(message)
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args(): quit(1);return
	var demo = load("res://scenes/art/quaternius_fantasy_v1/demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	demo.toggle_effects()
	var player = demo.player
	var view = player.presentation
	check(view.animator != null,"rig loaded")
	for clip in ["idle","run","stop","attack_light","attack_heavy"]:
		check(view.animator.has_animation(clip),"clip "+clip)
	check(view.atlas != null,"baked sprite atlas imported")
	check(view.animator.has_animation("walk"),"independent walk clip")
	Input.action_press("move_right")
	for i in range(5):await physics_frame
	check(view.clip=="walk","without Shift selects walk")
	var previous_phase:float=view.phase
	Input.action_press("sprint")
	for i in range(2):await physics_frame
	check(view.clip=="run","Shift selects run")
	check(fposmod(view.phase-previous_phase,1)<.15,"walk/run switch retains step phase")
	Input.action_release("sprint");Input.action_release("move_right")
	for i in range(2):await physics_frame
	check(view.clip.begins_with("stop_run_"),"run stop starts from its own phase")
	for i in range(20):await physics_frame
	check(view.clip=="idle","stop settles back into idle")
	var results: Array = []
	for mode in range(3):
		demo.set_mode(mode)
		player.position=Vector2(390,255)
		player.facing=Vector2.RIGHT
		player._combo_step=0
		player._combo_timer=0
		var contacts: Array=[]
		for heavy in [false,true]:
			while player.attack_timer>0: await physics_frame
			var before: int = demo.target.hits
			var started: float = player._time
			check(player.try_attack(heavy),"real attack accepted")
			var wait_frames:=0
			while demo.target.hits==before and wait_frames<80:
				await physics_frame
				wait_frames+=1
			var elapsed: float = player._time-started
			check(demo.target.hits==before+1,"one hit per attack in mode %d"%mode)
			var expected := .24 if heavy else .12
			check(absf(elapsed-expected)<.035,"contact timing mode %d %.4f"%[mode,elapsed])
			check(view.clip==("attack_heavy" if heavy else "attack_light"),"presentation follows real action")
			check(absf(view.sample_time-elapsed)<.02,"visual and damage share clock")
			contacts.append({"heavy":heavy,"elapsed":elapsed,"damage":demo._hits.back().damage})
			while player.attack_timer>0: await physics_frame
			await physics_frame
		results.append(contacts)
		# Facing/representation switches must not reset or advance the phase.
		Input.action_press("move_right");Input.action_press("sprint")
		for i in range(8): await physics_frame
		Input.action_release("move_right");Input.action_release("sprint")
		var phase: float = view.phase
		demo.set_mode((mode+1)%3)
		check(is_equal_approx(view.phase,phase),"mode switch retains gait")
		player.facing=Vector2(1,1).normalized()
		view.observe(player)
		check(is_equal_approx(view.phase,phase),"direction switch retains gait")
	for mode in [1,2]:
		for i in range(2):
			check(results[mode][i].damage==results[0][i].damage,"same damage A/B/C")
			check(absf(results[mode][i].elapsed-results[0][i].elapsed)<.018,"same hit window A/B/C")
	# Physics wall must still stop the same 6px body in all presentations.
	var polygon: PackedVector2Array = demo.wall.foundation_polygons()[0]
	var center := Vector2.ZERO
	for vertex in polygon: center += vertex
	center = center / polygon.size() + demo.wall.position
	var wall_results: Array[Vector2] = []
	for mode in range(3):
		demo.set_mode(mode)
		player.position=center+Vector2(60,0)
		Input.action_press("move_left");Input.action_press("sprint")
		var collisions := 0
		for i in range(28):
			await physics_frame
			collisions += player.get_slide_collision_count()
		Input.action_release("move_left");Input.action_release("sprint")
		check(collisions>0,"real wall collision mode %d"%mode)
		check(not Geometry2D.is_point_in_polygon(player.position-demo.wall.position,polygon),"wall keeps feet outside its solid base")
		wall_results.append(player.position)
	for end in wall_results: check(end.distance_to(wall_results[0])<.01,"same sliding/collision A/B/C")
	player.position=Vector2(390,255)
	player.facing=Vector2.RIGHT
	while player.attack_timer>0: await physics_frame
	var hits_before: int = demo.target.hits
	var event := InputEventKey.new()
	event.physical_keycode=KEY_J
	event.pressed=true
	root.push_input(event)
	await physics_frame
	check(player.attack_timer>0,"real keyboard J reaches embedded viewport player")
	event.pressed=false
	root.push_input(event)
	var delay: float=player._hit_delay
	for i in range(15):
		demo.set_mode(i%3)
		view.pose_at("attack_light",.12,i%2)
	check(demo.target.hits==hits_before,"rendering/switching never applies damage")
	check(player._hit_delay==delay,"rendering never advances combat clock")
	for i in range(25):await physics_frame
	check(demo.target.hits==hits_before+1,"keyboard attack hits once through presentation switches")
	var f := FileAccess.open("res://qa/quaternius_fantasy_v1/combat_results.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"attacks":results},"\t"))
	print("SENU_HIBRIDO checks=",checks," failures=",failures)
	demo.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
