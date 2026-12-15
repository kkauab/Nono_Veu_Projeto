extends SceneTree
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():quit(1);return
	var demo=load("res://scenes/art/senu_quaternius_v6/demo.tscn").instantiate()
	root.add_child(demo)
	demo.set_process_unhandled_key_input(false);demo.player.set_process_unhandled_input(false)
	demo.automation=false;demo.player.controls_enabled=false
	await process_frame;demo.toggle_effects();demo.recording=true
	var refined=demo.player.presentation
	var previous=preload("res://scripts/art/senu_quaternius_v5/presentation.gd").new();demo.player.add_child(previous)
	demo.player.equip_weapon(1)
	for version in range(2):
		var active=previous if version==0 else refined
		var inactive=refined if version==0 else previous
		inactive.set_mode(0);demo.player.presentation=active;demo.set_mode(1)
		for direction in [0,1,2,7]:
			demo.player.cancel_actions();demo.player.position=Vector2(300,250)
			var aim:=Vector2.from_angle(direction*PI/4);demo.player.facing=aim
			demo.target.position=demo.player.position+Vector2(aim.x,aim.y*.7)*32
			demo.status.text=("ANTES · encaixe alto e tira rígida" if version==0 else "DEPOIS · capa presa à ombreira")+" · ADAGAS"
			for frame in range(90):
				if frame==15:
					demo.player.controls_enabled=true
					assert(demo.player.try_attack(direction in [2,7]))
					demo.player.controls_enabled=false
				await process_frame
				if frame in [20,26]:
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://qa/senu_quaternius_v6/adagas_%s_%d_%d.png"%["antes" if version==0 else "depois",direction,frame])
	demo.player.presentation=refined
	assert(demo.player.accepted_attack_count==8 and demo._hits.size()==12)
	print("DAGGER_VIDEO_OK old/new, four directions, 12 s, FX off; 8 accepted actions, light and heavy / ",demo._hits.size()," real contacts")
	demo.queue_free();await process_frame;quit()
