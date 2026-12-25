extends SceneTree
## Abertura em teatro de sombras, dentro do jogo e com save isolado (-- --qa).
const Opening = preload("res://scripts/ui/opening_shadow.gd")
const Stage = preload("res://scripts/ui/shadow_stage.gd")
const Shapes = preload("res://scripts/ui/shadow_shapes.gd")
const Story = preload("res://resources/dialogue/opening_fisherman.gd")
var checks := 0
var failures: Array[String] = []
var world: Node2D
var film: Control

func _initialize() -> void: _run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)

func advance(seconds: float) -> void:
	while seconds > 0:
		film._process(minf(.05, seconds))
		seconds -= .05

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	for id: String in Shapes.DATA:
		for outline: PackedVector2Array in Shapes.piece(id): check(not Geometry2D.triangulate_polygon(outline).is_empty(), "A peça %s pode ser desenhada" % id)
	world = load("res://scenes/boot/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	world.start_journey()
	await process_frame
	film = world._opening_player
	check(film is Opening and world.opening_active, "O jogo abre com o teatro de sombras")
	film.set_process(false)
	film._has_focus = false
	film.begin()
	check(film.is_on_world() and film.resources_ready(), "A abertura está montada no mapa do jogo")
	var seen: Array[String] = []
	while film.in_prologue():
		film._process(.05)
		var here: String = film._theatre.stage().scene
		if here not in seen: seen.append(here)
	check(seen == ["incendio", "noite", "cais"], "O prólogo passa pelo incêndio, pela travessia e chega ao cais")
	check(film.elapsed == 0 and not film.dialogue_active, "A conversa só começa depois do prólogo")
	advance(1.9)
	var narrow := true
	for index in range(Story.LINES.size()):
		var line: Dictionary = Story.LINES[index]
		check(film.dialogue_active and film.dialogue_index == index and film._dialogue_view.full_text == line["text"], "A fala %d aparece inteira e na ordem" % index)
		advance(.5)
		await process_frame
		check(film._theatre.stage().scene == Stage.scene_for(index), "A fala %d tem a sua cena" % index)
		check(film._theatre.stage().speaker == line["speaker"], "Quem fala na linha %d é quem se mexe" % index)
		var place: Dictionary = film._dialogue_view.layout_snapshot()
		narrow = narrow and float(place["content_height"]) <= (place["text"] as Rect2).size.y + 1
		film.advance_dialogue()
		film.advance_dialogue()
		if index == 0: advance(2.4)
		elif index < Story.LINES.size() - 1: film._process(Opening.DIALOGUE_CUES[index + 1] - film.elapsed + .01)
	check(narrow, "Todas as falas cabem na legenda")
	check(film.elapsed >= 12 and not film.dialogue_active, "A última fala leva à partida")
	check(film._theatre.leaving == 0, "O pano ainda cobre o mapa quando Senu sai")
	advance(2.2)
	check(film._theatre.stage().scene == "partida", "Senu segue pelo caminho dos armazéns")
	film.seek(20.9)
	film._process(.02)
	check(film._theatre.leaving == 1.0 and film._hero.modulate == Color.WHITE, "No fim só resta o mapa do jogo, em cor")
	var last_camera: Vector2 = film._camera.position
	var exit: Vector2 = Opening.Layout.iso(Opening.WORLD_EXIT)
	check(last_camera.distance_to(exit + Vector2(0, -20)) < 2, "A câmera da abertura termina onde começa a do jogo")
	check(film._container.stretch_shrink == world.world_container.stretch_shrink, "O mapa tem o mesmo tamanho antes e depois da entrega")
	film._process(.2)
	await process_frame
	check(not world.opening_active and not paused and world.player.controls_enabled and world.player.position == exit, "O jogador assume Senu na ponta do cais")
	print("OPENING SHADOW CHECKS: %d failures=%s" % [checks, failures])
	paused = false
	quit(0 if failures.is_empty() else 1)
