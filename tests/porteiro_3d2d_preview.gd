extends SceneTree
## Porteiro na campanha, antes × depois (arte 3D+2D). Ator, HUD e encontro reais; slot de QA, nunca o progresso real.
##   godot --path . -s res://tests/porteiro_3d2d_preview.gd -- --qa                    -> qa/porteiro_campanha/depois
##   godot --path . -s res://tests/porteiro_3d2d_preview.gd -- --qa --porteiro-antigo  -> qa/porteiro_campanha/antes
## Roteiro: introdução (ajoelhado e de pé), caminhada, investida, varrida, sino, nomes, transição de fase e derrota.
const Data=preload("res://scripts/actors/gatekeeper_attack_data.gd")
const Boss=preload("res://scripts/actors/nameless_gatekeeper.gd")
const Fx=preload("res://scripts/actors/combat_fx.gd")
const Arte3D2D=preload("res://scripts/core/arte_3d2d.gd")
var game: Node2D
var boss: Boss
var origin:=Vector2.ZERO
var out:=""
var shot:=0

func _initialize() -> void:_run.call_deferred()

func _frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(320,135,640,450)).save_png(out+"/f_%03d.png"%shot)
	shot+=1

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(1);return
	out="res://qa/porteiro_campanha/"+("depois" if Arte3D2D.on("porteiro") else "antes")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for file in DirAccess.get_files_at(ProjectSettings.globalize_path(out)):DirAccess.remove_absolute(ProjectSettings.globalize_path(out).path_join(file))
	Fx.hitstop_enabled=false
	game=load("res://scenes/boot/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	Engine.max_fps=30
	game.set_physics_process(false)
	game.current_room="b1"
	game.nearest=null
	game.gatekeeper_encounter.set_process(false)
	game.hud.show_overlay("")
	for enemy in get_nodes_in_group("enemies"):enemy.set_physics_process(false)
	game.player.set_physics_process(false)
	game.player._fx.set_process(false)
	game.player._fx.set_physics_process(false)
	boss=game.boss
	origin=boss.position
	for id in ["seal_bells","seal_water","seal_stars"]:game.store.data["flags"][id]=true
	game.refresh_seals()
	game.player.reset_at(origin+Vector2(100,30))
	var camera: Camera2D=game.player.get_node("IsometricCamera")
	boss.begin_intro()
	game.gatekeeper_encounter._process(.02)
	for frame in range(24):
		game.gatekeeper_encounter._process(1./30)
		await _frame()
	var bubble=game.hud.get_node("NpcSpeechBubble")
	for i in range(3):bubble.advance()
	for frame in range(40):
		game.gatekeeper_encounter._process(1./30)
		await _frame()
	game.gatekeeper_encounter.finish_sequence()
	camera.top_level=true
	camera.global_position=origin+Vector2(28,-12)
	camera.reset_smoothing()
	camera.force_update_scroll()
	boss.reset_enemy()
	game.player.reset_at(origin+Vector2(180,0))
	boss.start_fight()
	for id in Data.load_data()["order"]:boss._cooldowns[id]=999
	for frame in range(45):
		boss._physics_process(1./30)
		await _frame()
	boss.reset_enemy()
	var points={"charge":Vector2(90,0),"sweep":Vector2(34,24),"bell":Vector2(0,-60),"names":Vector2(45,0)}
	for id in points:
		boss.performance.cancel_attack()
		boss.position=origin
		boss.phase=int(Data.definition(id)["phase"])
		boss.mode=Boss.Mode.APPROACH
		boss.encounter_active=true
		boss.health=boss.max_health
		game.player.reset_at(origin+points[id])
		game.player.invulnerability_timer=0
		game.player.cancel_actions()
		game.player._fx._particles.clear()
		boss.start_attack(id)
		var rate:=float(boss._config["phase_two_speed"]) if boss.phase==2 else 1.0
		for frame in range(ceili((Data.duration(Data.definition(id))/rate+.10)*30)):
			game.player.health=game.player.max_health
			game.player.invulnerability_timer=maxf(0,game.player.invulnerability_timer-1./30)
			boss._physics_process(1./30)
			game.player._fx._update_particles(1./30)
			game.player._fx.queue_redraw()
			await _frame()
	boss.reset_enemy()
	game.player.reset_at(origin+Vector2(80,20))
	boss.start_fight()
	boss.receive_hit(9999,game.player.position)
	game.gatekeeper_encounter._process(.02)
	for frame in range(50):
		game.gatekeeper_encounter._process(1./30)
		await _frame()
	game.gatekeeper_encounter.finish_sequence()
	boss.receive_hit(9999,game.player.position)
	game.gatekeeper_encounter._process(.02)
	for frame in range(60):
		game.gatekeeper_encounter._process(1./30)
		await _frame()
	game.gatekeeper_encounter.finish_sequence()
	print("PORTEIRO_PREVIEW ",out," quadros=",shot)
	game.queue_free()
	await process_frame
	Fx.hitstop_enabled=true
	quit()
