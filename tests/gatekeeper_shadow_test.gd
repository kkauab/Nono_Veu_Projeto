extends SceneTree
## Cenas em sombras do Porteiro e do limiar, dentro do jogo e com save isolado (-- --qa).
const Boss = preload("res://scripts/actors/nameless_gatekeeper.gd")
const Plan = preload("res://resources/dialogue/gatekeeper_shadow.gd")
const Approved = preload("res://resources/dialogue/gatekeeper_dialogue.gd")
const Shapes = preload("res://scripts/ui/shadow_shapes.gd")
const Stage = preload("res://scripts/ui/shadow_stage_gatekeeper.gd")
const HERE := Vector2(-2, 23)
var checks := 0
var failures: Array[String] = []
var game: Node2D
var encounter: Node

func _initialize() -> void: _run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func film() -> Control: return encounter._film

func camera() -> Camera2D: return game.player.get_node("IsometricCamera")

## Assiste à cena inteira, avançando cada fala, e devolve o que foi dito.
func watch(which: String) -> Array:
	var said: Array = []
	var scene := film()
	check(is_instance_valid(scene) and scene.active, "%s abre o teatro" % which)
	if not is_instance_valid(scene): return said
	check(paused and not game.hud.visible and not game.player.controls_enabled, "%s para o jogo e esconde o HUD" % which)
	check(scene.steps.size() == Plan.steps(which).size(), "%s usa o roteiro dela" % which)
	var guard := 0
	while is_instance_valid(scene) and scene.active and guard < 4000:
		guard += 1
		scene._process(.05)
		if not scene.active: break
		if scene.speaking() and scene._subtitles.visible and scene._subtitles.full_text != "":
			if not scene._subtitles.is_revealed():
				scene.advance()
				check(scene._subtitles.is_revealed(), "A primeira tecla mostra a fala inteira")
			else:
				said.append([scene._subtitles.active_speaker, scene._subtitles.full_text])
				check(scene._theatre.stage().scene == scene.steps[scene.index]["scene"], "A fala %d acontece no lugar certo" % scene.index)
				scene.advance()
	check(guard < 4000, "%s termina sozinha" % which)
	return said

func spoken(text: String) -> Array:
	var result: Array = []
	for line in text.split("\n\n"): result.append(Array(line.split(" — ", true, 1)))
	return result

func free_to_play(which: String) -> void:
	check(not paused and game.hud.visible and game.hud.overlay == "" and game.player.controls_enabled, "%s devolve o jogo" % which)
	check(game.world_container.material == null and not is_instance_valid(film()), "%s devolve a cor do mapa" % which)
	check(not camera().top_level, "%s devolve a câmera a Senu" % which)
	check(game.hud.is_processing_unhandled_input(), "%s devolve as teclas do HUD" % which)

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	for id: String in Shapes.DATA:
		for outline: PackedVector2Array in Shapes.piece(id): check(not Geometry2D.triangulate_polygon(outline).is_empty(), "A peça %s pode ser desenhada" % id)
	game = load("res://scenes/boot/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	encounter = game.gatekeeper_encounter
	encounter.set_process(false)
	game.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"): enemy.set_physics_process(false)
	game.player.set_physics_process(false)
	for flag in ["seal_bells", "seal_water", "seal_stars"]: game.store.data["flags"][flag] = true
	game.refresh_seals()
	game.hud.show_overlay("")
	game.player.reset_at(PortLayout.iso(HERE))
	game.current_room = "b1"

	# Chegada: as falas aprovadas, na ordem, e a luta começa.
	encounter._process(.02)
	encounter._process(.02)
	check(encounter.sequence == "intro", "Entrar na arena começa a chegada")
	var before := camera().global_position
	check(watch("intro") == spoken(Approved.INTRO), "A chegada diz as falas aprovadas, sem mudar nada")
	free_to_play("A chegada")
	check(game.boss.encounter_active and encounter.gate_locked, "A luta começa com o portão fechado")
	check(camera().global_position.is_equal_approx(before), "A câmera não saiu do lugar")
	check("gatekeeper_intro_seen" in game.store.data["collected"], "A chegada só passa uma vez")

	# Metade da luta: no mapa, em sombra e ouro.
	game.boss.receive_hit(400, game.player.position)
	encounter._process(.02)
	for index in range(20): encounter._process(.05)
	check(encounter.sequence == "phase" and not is_instance_valid(film()) and game.hud.overlay == "dialog", "A metade da luta não sai do mapa")
	check(game.world_container.material is ShaderMaterial, "O mapa perde a cor enquanto ele grita")
	encounter.finish_sequence()
	for index in range(20): encounter._process(.05)
	check(game.boss.phase == 2, "A segunda fase começa")
	free_to_play("A metade da luta")

	# Derrota: a vitória só vale depois da cena, e o portão aparece.
	game.boss.receive_hit(9999, game.player.position)
	encounter._process(.02)
	check(not game.store.data["flags"]["boss"], "A vitória espera a cena")
	check(watch("defeat") == spoken(Approved.DEFEAT), "A derrota diz as falas aprovadas")
	check(game.store.data["flags"]["boss"] and game.store.data["fragments"] == 2, "A vitória e a recompensa valem uma vez")
	check(encounter._reveal_left > 0 and camera().top_level, "A câmera vai até o portão aberto")
	for index in range(30): encounter._process(.05)
	free_to_play("A derrota")

	# Limiar: a cena nova no lugar da caixa de texto.
	game.player.position = PortLayout.iso(Vector2(-18, 25))
	game.set_physics_process(true)
	await physics_frame
	await physics_frame
	game.set_physics_process(false)
	check(game.store.data["flags"]["complete"], "Pisar no limiar conclui a passagem")
	encounter._process(.02)
	check(encounter.sequence == "limiar", "O limiar começa a cena do eco")
	check(watch("limiar") == spoken(Plan.THRESHOLD_TEXT), "O limiar diz as falas novas")
	free_to_play("O limiar")
	game.set_physics_process(true)
	await physics_frame
	await physics_frame
	game.set_physics_process(false)
	encounter._process(.02)
	check(encounter.sequence == "", "O limiar não se repete")

	# Pular de qualquer passo devolve o jogo.
	for kind in ["intro", "defeat", "limiar"]:
		for step in range(Plan.steps(kind).size()):
			encounter._start_film(kind)
			for index in range(32): film()._process(.05)
			film()._open(step)
			film()._process(.05)
			encounter.sequence = "limiar"
			film().close(true)
			free_to_play("Pular %s no passo %d" % [kind, step])

	# A apresentação antiga continua disponível.
	set_meta("nono_cenas_porteiro_antigas", true)
	encounter._start_sequence("defeat")
	check(not is_instance_valid(film()) and game.hud.overlay == "dialog", "--cenas-porteiro-antigas volta aos balões")
	encounter.sequence = ""
	encounter._restore()
	check(not encounter.open_threshold(), "--cenas-porteiro-antigas volta ao texto do limiar")
	print("GATEKEEPER SHADOW checks=%d failures=%s" % [checks, failures])
	quit(0 if failures.is_empty() else 1)
