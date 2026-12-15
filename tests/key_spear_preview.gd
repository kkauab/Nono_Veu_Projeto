extends SceneTree
const Moves=preload("res://scripts/actors/key_spear_moves.gd")
const OUT="res://qa/chave_lanca/runtime/"
var game: Node2D
func _initialize() -> void:_run.call_deferred()
func frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
func capture(name: String) -> void:
	await frame();root.get_texture().get_image().save_png(OUT+name+".png")
func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(1);return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	preload("res://scripts/actors/combat_fx.gd").hitstop_enabled=false
	game=load("res://scenes/boot/main.tscn").instantiate();root.add_child(game)
	await process_frame
	Engine.max_fps=30
	game.set_physics_process(false);game.player.set_physics_process(false);game.player._fx.set_process(false);game.player._fx.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):enemy.set_physics_process(false)
	preload("res://tests/gatekeeper_test_tools.gd").defeat(game)
	game.hud.show_overlay("");game.hud.message_time=0;game.current_room="b1";game.nearest=null
	var hero: SenuPlayer=game.player
	var origin:=PortLayout.iso(Vector2(-6,23))+Vector2(60,20)
	hero.reset_at(origin);hero.invulnerability_timer=0;hero.equip_weapon(2)
	var camera: Camera2D=hero.get_node("IsometricCamera")
	camera.top_level=true;camera.global_position=origin+Vector2(10,-14);camera.reset_smoothing();camera.force_update_scroll()
	game.hud.set("_book_inventory_selected","p01_chave_lanca_porteiro");game.hud.set("_book_inventory_filter","Armas");game.hud.show_overlay("inventory")
	await capture("arma_equipada_inventario")
	game.hud.show_overlay("")
	for i in range(8):
		hero.facing=Vector2.RIGHT.rotated(i*PI/4)
		await capture("empunhadura_%d"%i)
	var targets: Array[VeilEnemy]=[]
	for i in range(3):
		var enemy:=VeilEnemy.new();enemy.enemy_id="spear_visual_%d"%i;enemy.archetype="keeper"
		game.actors.add_child(enemy);enemy.set_physics_process(false);enemy.target=null;enemy.max_health=500;enemy.health=500
		targets.append(enemy)
	for id in ["light","heavy","power"]:
		hero.reset_at(origin);hero.equip_weapon(2);hero.invulnerability_timer=0
		hero.facing=Vector2.RIGHT if id=="light" else Vector2(1,1).normalized()
		for i in range(targets.size()):
			var direction:=hero.facing.rotated(i*TAU/3)
			targets[i].position=origin+Vector2(direction.x,direction.y*.7)*(45+i*8)
			targets[i].health=500;targets[i].dead=false
		hero._fx._particles.clear();await frame()
		if id=="power":hero.try_power()
		else:hero.try_attack(id=="heavy")
		for tick in range(ceili((Moves.duration(id)+.2)*30)):
			hero._physics_process(1./30);hero._fx._process(1./30)
			game.hud.message_time=0
			for enemy in targets:enemy._physics_process(1./30)
			await frame()
			var image:=root.get_texture().get_image()
			image.get_region(Rect2i(380,200,520,420)).save_png(OUT+id+"_%03d.png"%tick)
			if tick==ceili(Moves.contact_time(id)*30)+3:image.save_png(OUT+id+"_impacto.png")
		print("SPEAR CAPTURE ",id," damage=",500-targets[0].health," other_targets=",[500-targets[1].health,500-targets[2].health])
	game.queue_free();await process_frame
	preload("res://scripts/actors/combat_fx.gd").hitstop_enabled=true
	print("KEY SPEAR PREVIEW complete; actual game actor and isolated QA")
	quit()
