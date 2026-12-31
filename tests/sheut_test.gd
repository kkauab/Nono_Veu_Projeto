extends SceneTree
## Fase 6, entrega 2: a mecânica do Sheut (soul_sheut.gd) no mundo real, com peças de mentira
## criadas aqui no chão das Catacumbas: uma grade do grupo `sheut_bars`, uma alavanca e uma placa
## do grupo `sheut_targets`. As salas de verdade são de outra obra.
## Precisa do mundo: -- --qa (arquivo em user://qa).

const MainScene = preload("res://scenes/boot/main.tscn")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const Puzzles = preload("res://scripts/world/catacombs_puzzles.gd")

## A grade e a alavanca nos lugares que a especificação dá à Câmara da Sombra.
const BODY := Vector2(39, 10.3)
const GRADE := [Vector2(37.5, 11.5), Vector2(40.5, 11.5)]
const LEVER := Vector2(39, 13.2)
const PLATE := Vector2(39, 13.6)

var checks := 0
var failures: Array[String] = []
var world: Node2D
var sheut: Node
var gate: PortGate
var lever: MockLever
var said: Array = []
var session_dir := ""


## Alavanca de mentira: a sombra abre a grade sem gravar; o corpo puxa pelo caminho normal e grava.
class MockLever extends PortInteractable:
	var gate: PortGate
	var pulled := false
	var opens := 0
	var undo_log: Array = []

	func _ready() -> void:
		kind = "isle_altar"
		label = "Puxar a alavanca"
		add_to_group("sheut_targets")
		super._ready()

	func footprint() -> PackedVector2Array:
		return PackedVector2Array()

	func sheut_kind() -> String:
		return "lever"

	func promise_open(_game) -> bool:
		if gate.opened:
			return false
		opens += 1
		gate.open()
		return true

	func promise_kept(_game) -> bool:
		return pulled

	func promise_undo(game) -> void:
		undo_log.append({"at": game.player.global_position, "camera": game.player.get_node("IsometricCamera").position, "state": Sheut.of(game).state})
		gate.close()

	func extra_activate(game) -> bool:
		pulled = true
		active = false
		game.store.collect(item_id, 0)
		gate.open()
		return true

	func _draw() -> void:
		draw_rect(Rect2(-5, -3, 10, 4), Color("4a4038"))
		var tip := Vector2(6, -20) if pulled else Vector2(-6, -20)
		draw_line(Vector2(0, -2), tip, Color("ae8d57"), 2)
		draw_rect(Rect2(tip - Vector2(2, 2), Vector2(4, 4)), Color("dcc28c"))
		if highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 23, 0, TAU, 24, Color("dcc28c"), 1)


## Placa de mentira: pesa enquanto alguém está em cima.
class MockPlate extends Node2D:
	var gate: PortGate
	var game: Node
	var item_id := "qa_sheut_placa"
	var effect := true
	var touched := 0
	var undone := 0

	func _ready() -> void:
		add_to_group("sheut_targets")

	func _process(_delta: float) -> void:
		queue_redraw()

	func sheut_kind() -> String:
		return "plate"

	func promise_open(_game) -> bool:
		touched += 1
		if not effect or gate == null or gate.opened:
			return false
		gate.open()
		return true

	func promise_kept(game) -> bool:
		if not Sheut.weighs(game, global_position, Sheut.PLATE_RADIUS):
			return false
		game.store.collect(item_id, 0)
		return true

	func promise_undo(_game) -> void:
		undone += 1
		if gate != null:
			gate.close()

	func _draw() -> void:
		var lit: bool = game != null and Sheut.weighs(game, global_position, Sheut.PLATE_RADIUS)
		var quad := PackedVector2Array([Vector2(-14, 0), Vector2(0, -7), Vector2(14, 0), Vector2(0, 7)])
		draw_colored_polygon(quad, Color("5a5270") if not lit else Color("8a7fb8"))


func _init() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)


func _finish(status: String) -> void:
	_keys_up()
	for failure in failures: print("FAIL ", failure)
	print("SHEUT_TEST status=%s checks=%d failures=%d" % [status, checks, failures.size()])
	quit(0 if failures.is_empty() and status == "ok" else 1)


func _run() -> void:
	create_timer(170.0).timeout.connect(func(): _finish("timeout"))
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE sheut test needs the real world; append -- --qa")
		quit(1)
		return
	session_dir = "user://qa/sheut_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	world = MainScene.instantiate()
	world.qa_save_path = session_dir + "/world.json"
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	paused = false
	world.store.path = session_dir + "/world.json"
	world.store.data["flags"]["boss"] = true
	world.store.data["flags"]["complete"] = true
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	sheut = Sheut.of(world)
	world.player.combat_feedback.connect(func(text: String, _color: Color): said.append(text))
	_check(sheut != null, "O Sheut está ligado ao mundo")
	await _test_without_soul()
	await _test_grant()
	_build_pieces()
	await _test_bars_and_focus()
	await _test_keep_lever()
	await _test_break_order()
	await _test_plate()
	await _test_water_void_leash()
	await _test_damage_in_phase()
	await _test_enemies()
	await _test_pause_and_tower()
	await _test_dialog_in_promise()
	await _test_disk()
	await _test_death_in_promise()
	_finish("ok")


# ---------------------------------------------------------------- ajudas

func _at(tile: Vector2) -> Vector2:
	return Layout.iso(Plan.at(tile))


func _tile(point: Vector2) -> Vector2:
	return Layout.unproject(point) - Vector2(Plan.ORIGIN)


func _place(tile: Vector2) -> void:
	world.player.reset_at(_at(tile))
	world.player.controls_enabled = true
	world.player.get_node("IsometricCamera").reset_smoothing()


## Inclina as teclas para andar na direção de um eixo de tiles (corpo ou sombra).
func _steer(tile_direction: Vector2) -> void:
	_keys_up()
	var screen := Vector2((tile_direction.x - tile_direction.y) * 32.0, (tile_direction.x + tile_direction.y) * 16.0)
	var input := Vector2(screen.x, screen.y / Sheut.ISO_Y).normalized()
	if input.x > 0.0: Input.action_press("move_right", input.x)
	if input.x < 0.0: Input.action_press("move_left", -input.x)
	if input.y > 0.0: Input.action_press("move_down", input.y)
	if input.y < 0.0: Input.action_press("move_up", -input.y)


func _keys_up() -> void:
	for action in ["move_right", "move_left", "move_down", "move_up", "interact", Sheut.ACTION]:
		if InputMap.has_action(action): Input.action_release(action)


## Aperta dentro de um quadro de física, como o teclado faria.
func _tap(action: String) -> void:
	await physics_frame
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)


func _frames(count: int) -> void:
	for index in range(count): await physics_frame


func _wait_idle(limit: float) -> void:
	var left := limit
	while sheut.state != Sheut.State.IDLE and left > 0.0:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second


func _wait_cooldown() -> void:
	while sheut.cooldown > 0.0 or sheut.state == Sheut.State.SHADOW: await physics_frame


func _camera() -> Camera2D:
	return world.player.get_node("IsometricCamera")


func _controls_drawn(text: String) -> bool:
	world.hud.show_overlay("controls")
	await process_frame
	await process_frame
	var book: Control = world.hud.get_node("PauseNotebook")
	Ink.trace = []
	book.queue_redraw()
	await process_frame
	await process_frame
	var found: bool = Ink.trace.any(func(item: Dictionary) -> bool: return str(item["text"]) == text)
	Ink.trace = null
	world.hud.show_overlay("")
	paused = false
	return found


# ---------------------------------------------------------------- 1: sem a alma, com a alma

func _test_without_soul() -> void:
	var on_v: Array = []
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			# Ctrl+V (ui_paste) é colar texto, não uma tecla do jogo.
			if event is InputEventKey and (event.physical_keycode == KEY_V or event.keycode == KEY_V) and not (event.ctrl_pressed or event.command_or_control_autoremap or event.meta_pressed):
				on_v.append(str(action))
	_check(on_v == [Sheut.ACTION], "Só a ação do Sheut usa V (%s)" % [on_v])
	_place(BODY)
	said.clear()
	await _tap(Sheut.ACTION)
	_check(sheut.state == Sheut.State.IDLE and world.player.controls_enabled and said.is_empty(), "Sem a alma, V não faz nada nem diz nada")
	_check(not Sheut.release(world), "Sem a alma, a sombra não sai")
	_check(not await _controls_drawn("Sheut · a Sombra"), "Sem a alma, a linha do Sheut não aparece nos controles")


func _test_grant() -> void:
	var data: Dictionary = world.store.data
	data["souls"] = ["ren"]
	_check(Sheut.grant(world), "O pedestal entrega o Sheut")
	_check(data["souls"] == ["ren", "sheut"] and "cata_sheut" in data["collected"], "Save: souls = [ren, sheut] e cata_sheut")
	_check(not Sheut.grant(world) and data["souls"].size() == 2, "Entregar de novo não duplica")
	_check(Souls.valid(data["souls"]), "A validação do save aceita as duas almas")
	_check(Souls.SOULS["sheut"]["key"] == "V" and Souls.title("sheut") == "Sheut · a Sombra", "Tecla V e título da alma")
	# A página de controles com as duas almas cabe em todos os tamanhos (como notebook_layout_test).
	for size in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = size
		await process_frame
		world.hud._geometry()
		world.hud.show_overlay("controls")
		await process_frame
		await process_frame
		var book: Control = world.hud.get_node("PauseNotebook")
		Ink.trace = []
		book.queue_redraw()
		await process_frame
		await process_frame
		var unit: float = .5 * book._ui_scale
		var rows: Array = []
		var found := false
		for item: Dictionary in Ink.trace:
			var canvas: Control = item["canvas"]
			if not is_instance_valid(canvas) or canvas.name == "NotebookSketch": continue
			var rect: Rect2 = item["rect"]
			rect.position += (canvas.global_position - book.global_position) / unit
			if rect.position.y >= 870: continue
			found = found or str(item["text"]) == "Sheut · a Sombra"
			_check(rect.end.y <= 868 and rect.position.y >= 76, "%d controles: texto dentro da página: %s %s" % [size.x, item["text"], rect])
			for other in rows:
				if other[0].begins_with(item["text"]) or str(item["text"]).begins_with(other[0]): continue
				if other[1].intersects(rect.grow(-1)): _check(false, "%d controles: textos sobrepostos: %s / %s" % [size.x, other[0], item["text"]])
			rows.append([str(item["text"]), rect])
		Ink.trace = null
		_check(found, "%d controles: com a alma, aparece a linha do Sheut" % size.x)
	world.hud.show_overlay("")
	paused = false
	root.size = Vector2i(1280, 720)
	await process_frame


func _build_pieces() -> void:
	# As peças reais da Câmara e do Alagado (catacombs_puzzles.gd) ocupam os mesmos lugares: ficam
	# resolvidas, para só as de mentira responderem aqui.
	world.store.data["collected"].append_array(["cata_grade_sombra", "cata_ponte_afogado"])
	Puzzles.sync(world)
	var a := _at(GRADE[0])
	var b := _at(GRADE[1])
	gate = PortGate.new()
	gate.name = "GradeDeMentira"
	gate.gate_id = "aqueduct"
	gate.position = (a + b) * .5
	gate.end_a = a - gate.position
	gate.end_b = b - gate.position
	world.actors.add_child(gate)
	lever = MockLever.new()
	lever.item_id = "qa_sheut_alavanca"
	lever.gate = gate
	lever.position = _at(LEVER)
	world.actors.add_child(lever)


# ---------------------------------------------------------------- 2 e 5: grades, paredes, E da sombra

func _test_bars_and_focus() -> void:
	# Um objeto ao lado do corpo: com a sombra solta, o E não o aciona.
	var decoy := MockLever.new()
	decoy.item_id = "qa_sheut_isca"
	decoy.gate = PortGate.new()
	decoy.remove_from_group("sheut_targets")
	decoy.position = _at(BODY + Vector2(-.5, 0))
	world.actors.add_child(decoy)
	decoy.remove_from_group("sheut_targets")
	_place(BODY)
	await _frames(2)
	_check(world.nearest == decoy, "Antes da sombra, o objeto ao lado do corpo é o mais perto")
	said.clear()
	await _tap(Sheut.ACTION)
	_check(sheut.state == Sheut.State.SHADOW, "V solta a sombra")
	_check(not world.player.controls_enabled and world.player.velocity == Vector2.ZERO, "O corpo para: controles desligados, velocidade zero")
	_check(world.player.gesture == "meditar" and world.player.self_modulate != Color.WHITE, "O corpo se ajoelha e fica apagado")
	_check("SHEUT" in said, "O aviso SHEUT aparece")
	_check(world.nearest == null and not decoy.highlighted, "Com a sombra solta, o aviso não fica no objeto do corpo")
	await _tap("interact")
	_check(not decoy.pulled, "E na fase não aciona o objeto perto do corpo")
	# A grade de mentira ainda não está em sheut_bars: barra a sombra como parede.
	var base: Vector2 = sheut._camera_base
	_steer(Vector2(0, 1))
	await create_timer(.9).timeout
	_keys_up()
	var stopped: float = _tile(sheut.shadow.global_position).y
	_check(stopped < GRADE[0].y, "Grade fora do grupo barra a sombra (y=%.2f)" % stopped)
	_check(stopped > BODY.y + .6, "A sombra andou até a grade (y=%.2f)" % stopped)
	_check(world.player.global_position.distance_to(_at(BODY)) < .5, "O corpo não se moveu com as teclas")
	_check(_camera().position != base, "A câmera vai para o meio entre corpo e sombra")
	await _tap(Sheut.ACTION)
	_check(sheut.state == Sheut.State.IDLE and world.player.controls_enabled, "V de novo encerra a fase e devolve o controle")
	_check(_camera().position == base, "A câmera volta ao lugar")
	_check(world.player.self_modulate == Color.WHITE and world.player.gesture == "", "O corpo volta à cor e ao repouso")
	_check(absf(sheut.cooldown - Sheut.COOLDOWN_CANCEL) < .1, "Encerrar sem efeito: recarga de 1 s")
	said.clear()
	_check(not Sheut.release(world) and "SHEUT · a sombra ainda volta" in said, "Na recarga, só um texto curto")
	decoy.gate.free()
	decoy.queue_free()
	await _wait_cooldown()
	# Paredes: para o norte, a sombra para na borda da sala e nunca sai do chão.
	_place(Vector2(39, 4))
	await _frames(2)
	Sheut.release(world)
	_steer(Vector2(-1, -1))
	await create_timer(1.0).timeout
	var ground: Node = world.get_meta("catacombs_ground")
	var wall_tile := Layout.unproject(sheut.shadow.global_position)
	_check((_tile(sheut.shadow.global_position) - Vector2(39, 4)).length() > 1.5, "A sombra correu até a parede")
	_check(ground.tiles.has(Vector2i(wall_tile.round())), "A parede barra a sombra (%s)" % [_tile(sheut.shadow.global_position)])
	# Sem a parede (exceção de teste), o vazio ainda barra.
	for child in ground.get_children():
		if child is StaticBody2D and child.name == "Walls": sheut.shadow.add_collision_exception_with(child)
	await create_timer(.6).timeout
	_keys_up()
	var void_tile := Layout.unproject(sheut.shadow.global_position)
	_check(ground.tiles.has(Vector2i(void_tile.round())), "Sem parede, o vazio barra a sombra (%s)" % [_tile(sheut.shadow.global_position)])
	await _tap(Sheut.ACTION)
	await _wait_cooldown()
	gate.add_to_group(Sheut.BARS)


func _release_to_lever() -> void:
	_place(BODY)
	await _frames(2)
	_check(Sheut.release(world), "A sombra sai diante da grade")
	_steer(Vector2(0, 1))
	var left := 2.0
	while world.nearest != lever and left > 0.0 and sheut.state == Sheut.State.SHADOW:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	_keys_up()


## O corpo anda até a alavanca e aperta E (o caminho normal do port_demo).
func _body_pulls() -> void:
	_steer(Vector2(0, 1))
	var left := 3.0
	while world.player.global_position.distance_to(lever.position) > 26.0 and left > 0.0:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	_keys_up()
	await _tap("interact")
	await _frames(2)


func _test_keep_lever() -> void:
	await _release_to_lever()
	_check(_tile(sheut.shadow.global_position).y > GRADE[0].y, "A sombra passa a grade do grupo sheut_bars")
	_check(world.nearest == lever and lever.highlighted, "O aviso de interação segue a sombra até a alavanca")
	var started: Array = []
	sheut.promise_started.connect(func(piece): started.append(piece), CONNECT_ONE_SHOT)
	await _tap("interact")
	_check(started == [lever] and sheut.state == Sheut.State.PROMISE and sheut.target == lever, "E da sombra na alavanca: começa a promessa")
	_check(world.hud.message == Sheut.FIRST_PROMISE and world.store.data["flags"].get(Sheut.FIRST_FLAG, false), "A primeira promessa da jornada diz a regra: %s" % world.hud.message)
	_check(gate.opened and lever.opens == 1, "Já vale: a grade abre na hora")
	_check(not "qa_sheut_alavanca" in world.store.data["collected"], "A sombra não grava o ID")
	_check(world.player.controls_enabled and world.player.gesture == "", "Na promessa o corpo está livre")
	_check(sheut.trace.size() >= 3 and sheut.trace.any(func(step): return str(step["a"]) == "lever:qa_sheut_alavanca"), "O registro da sombra guarda posição e ação (%d passos)" % sheut.trace.size())
	_check(Sheut.promising(world) and not Sheut.capturing(world), "Há promessa aberta (a escada pode perguntar)")
	said.clear()
	_check(not Sheut.release(world) and "SHEUT · a sombra espera o corpo" in said, "Uma promessa por vez")
	await _body_pulls()
	_check(sheut.state == Sheut.State.IDLE and "PROMESSA CUMPRIDA" in said, "O corpo puxa a alavanca: promessa cumprida")
	_check("qa_sheut_alavanca" in world.store.data["collected"] and gate.opened and lever.undo_log.is_empty(), "Cumprida: o ID entra em collected e a grade fica aberta")
	_check(absf(sheut.cooldown - Sheut.COOLDOWN) < .1, "Depois do uso, recarga de 2 s")


func _reset_lever() -> void:
	lever.pulled = false
	lever.active = true
	lever.undo_log.clear()
	world.store.data["collected"].erase("qa_sheut_alavanca")
	gate.close()
	await _frames(2)
	await _wait_cooldown()


func _test_break_order() -> void:
	await _reset_lever()
	world.hud.message = ""
	await _release_to_lever()
	_check(world.hud.message == "SHEUT", "Na segunda vez o aviso volta a SHEUT: %s" % world.hud.message)
	await _tap("interact")
	_check(sheut.state == Sheut.State.PROMISE, "Segunda promessa aberta")
	var start: Vector2 = sheut.start
	var base: Vector2 = sheut._camera_base
	# O corpo atravessa a grade aberta e segue sem puxar.
	_steer(Vector2(0, 1))
	await create_timer(.8).timeout
	_steer(Vector2(1, 0))
	await create_timer(.4).timeout
	_keys_up()
	var health: int = world.player.health
	_check(world.player.global_position.distance_to(start) > 40.0, "O corpo se afastou do ponto de partida")
	var broke: Array = []
	sheut.promise_broken.connect(func(piece): broke.append(piece), CONNECT_ONE_SHOT)
	sheut.promise_left = 1.0
	said.clear()
	await _wait_idle(2.0)
	_check(broke == [lever] and "A PROMESSA SE DESFEZ" in said, "O tempo acaba: a promessa se desfaz")
	_check(world.player.global_position.distance_to(start) <= 1.0, "O corpo volta ao ponto de partida (±1 px)")
	_check(not gate.opened, "A grade fecha")
	_check(world.player.health == health, "Falhar não tira vida")
	_check(lever.undo_log.size() == 1, "A peça desfaz uma vez")
	if lever.undo_log.size() == 1:
		var undo: Dictionary = lever.undo_log[0]
		_check(undo["at"].distance_to(start) <= 1.0, "Ordem: o corpo já estava no ponto de partida quando a peça desfez")
		_check(undo["camera"] == base, "Ordem: a câmera já tinha voltado quando a peça desfez")
		_check(undo["state"] == Sheut.State.IDLE, "Ordem: a promessa já tinha terminado quando a peça desfez")
	_check(_camera().position == base and world.player.controls_enabled, "Câmera no lugar e controles ligados depois de falhar")
	_check(not "qa_sheut_alavanca" in world.store.data["collected"], "Falhar não grava nada")


func _test_plate() -> void:
	await _reset_lever()
	lever.remove_from_group(Sheut.TARGETS)
	var plate := MockPlate.new()
	plate.gate = gate
	plate.game = world
	plate.position = _at(PLATE)
	world.actors.add_child(plate)
	_place(BODY)
	await _frames(2)
	Sheut.release(world)
	_steer(Vector2(0, 1))
	var left := 2.0
	while sheut.state == Sheut.State.SHADOW and left > 0.0:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	_keys_up()
	_check(plate.touched == 1 and sheut.state == Sheut.State.PROMISE and gate.opened, "Pisar a placa aciona sozinho e começa a promessa")
	said.clear()
	_steer(Vector2(0, 1))
	left = 4.0
	while sheut.state == Sheut.State.PROMISE and left > 0.0:
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	_keys_up()
	_check("PROMESSA CUMPRIDA" in said and plate.item_id in world.store.data["collected"] and plate.undone == 0, "O corpo pisa a mesma placa: cumprida")
	plate.queue_free()
	lever.add_to_group(Sheut.TARGETS)
	await _wait_cooldown()


# ---------------------------------------------------------------- 2: água funda, vazio e limite

func _test_water_void_leash() -> void:
	var deep := MockPlate.new()
	deep.effect = false
	deep.game = world
	deep.position = _at(Vector2(17, 19))
	world.actors.add_child(deep)
	_place(Vector2(17, 21.6))
	await _frames(2)
	Sheut.release(world)
	_steer(Vector2(0, -1))
	await create_timer(1.0).timeout
	_keys_up()
	var tile := Layout.unproject(sheut.shadow.global_position)
	_check(Plan.tiles().get(Vector2i(tile.round()), {}).get("kind", "") == "deep", "A sombra anda sobre a água funda (%s)" % [_tile(sheut.shadow.global_position)])
	_check(deep.touched == 1 and sheut.state == Sheut.State.SHADOW, "Placa sem efeito: nada prometido, a fase segue")
	_check(not sheut.shadow._ground(_at(Vector2(17, 40))) and sheut.shadow._ground(_at(Vector2(17, 19))), "Vazio recusado, água funda aceita")
	await _tap(Sheut.ACTION)
	_check(sheut.state == Sheut.State.IDLE, "Sem promessa, sem custo além da recarga curta")
	deep.queue_free()
	await _wait_cooldown()
	# Limite de 12 tiles, deslizando na borda.
	_place(Vector2(15, 18))
	await _frames(2)
	Sheut.release(world)
	var farthest := 0.0
	_steer(Vector2(1, 1))
	for index in range(int(3.6 * Engine.physics_ticks_per_second)):
		await physics_frame
		if sheut.state != Sheut.State.SHADOW: break
		farthest = maxf(farthest, (Layout.unproject(sheut.shadow.global_position) - Layout.unproject(sheut.start)).length())
	var slid_from: Vector2 = sheut.shadow.global_position if is_instance_valid(sheut.shadow) else Vector2.ZERO
	_steer(Vector2(1, -.6))
	for index in range(int(.6 * Engine.physics_ticks_per_second)):
		await physics_frame
		if sheut.state != Sheut.State.SHADOW: break
		farthest = maxf(farthest, (Layout.unproject(sheut.shadow.global_position) - Layout.unproject(sheut.start)).length())
	_keys_up()
	_check(farthest <= Sheut.LEASH_TILES + .02, "A sombra nunca passa de 12 tiles (%.2f)" % farthest)
	_check(farthest >= Sheut.LEASH_TILES - .5, "O limite foi alcançado (%.2f)" % farthest)
	_check(is_instance_valid(sheut.shadow) and sheut.shadow.global_position.distance_to(slid_from) > 10.0, "Na borda do limite a sombra desliza")
	await _wait_idle(2.0)
	_check(sheut.state == Sheut.State.IDLE and world.player.controls_enabled, "Aos 5 s a fase acaba sozinha")
	await _wait_cooldown()


# ---------------------------------------------------------------- 4: dano na fase

func _test_damage_in_phase() -> void:
	_place(BODY)
	await _frames(2)
	var was_open := gate.opened
	Sheut.release(world)
	_steer(Vector2(0, 1))
	await create_timer(.3).timeout
	_keys_up()
	var health: int = world.player.health
	var base: Vector2 = sheut._camera_base
	world.player.invulnerability_timer = 0.0
	world.player.receive_hit(5, world.player.global_position + Vector2(20, 0))
	await _frames(2)
	_check(sheut.state == Sheut.State.IDLE and world.player.controls_enabled, "Dano no corpo cancela a fase e religa os controles")
	_check(world.player.health == health - 5, "O dano é só o do golpe (%d → %d)" % [health, world.player.health])
	_check(_camera().position == base and gate.opened == was_open, "Sem efeito a desfazer; câmera no lugar")
	world.player.heal_full()
	await _wait_cooldown()


# ---------------------------------------------------------------- 6: inimigos acordados

func _test_enemies() -> void:
	var voice: VeilEnemy = null
	for enemy in get_nodes_in_group("enemies"):
		if enemy.enemy_id == "voz_que_foi": voice = enemy
	_check(voice != null, "A Voz que foi existe")
	if voice == null: return
	_place(Vector2(37, 24))
	await _frames(2)
	_check(world.player.global_position.distance_to(voice.global_position) <= Sheut.ENEMY_REACH, "Senu está a menos de 155 px da Voz")
	voice.state = VeilEnemy.State.CHASE
	said.clear()
	_check(not Sheut.release(world) and "SHEUT · olhos demais" in said, "Não começa com inimigo acordado perto")
	voice.state = VeilEnemy.State.WAIT
	_check(Sheut.release(world), "Começa com o inimigo dormindo")
	await _tap(Sheut.ACTION)
	await _wait_cooldown()
	await _test_cast(voice)


## Depois da vitória das Irmãs, V perto de inimigo acordado lança a marca (a regra dos 155 px acima
## continua para quem não venceu).
func _test_cast(voice: VeilEnemy) -> void:
	var player: SenuPlayer = world.player
	var home := voice.global_position
	var life := voice.health
	voice.set_physics_process(false)
	voice.state = VeilEnemy.State.CHASE
	world.store.data["defeated"].append("irmas_do_eco")
	player.global_position = home + Vector2(70, 0)
	player.facing = Vector2.LEFT
	await physics_frame
	said.clear()
	_check(Sheut.release(world) and sheut.state == Sheut.State.CAST, "Vencidas as Irmãs, V perto de inimigo acordado lança a sombra %s" % [said])
	_check(not player.controls_enabled, "O corpo fica preso ao lançar")
	await create_timer(.12).timeout
	_check(not player.controls_enabled, "Aos 0,12 s o corpo ainda está preso")
	await create_timer(.20).timeout
	_check(player.controls_enabled and player.try_dodge(), "Passados 0,25 s o corpo esquiva")
	_check(voice.has_meta(Sheut.MARK) and voice.health == life, "A sombra marca e não fere")
	_check(voice.get_node_or_null("SombraPresa") != null, "A sombra de Senu fica presa aos pés do marcado")
	_check(sheut.promise_left <= 0.0 or sheut.state == Sheut.State.IDLE, "O lançamento não abre promessa nem fase")
	_check(not Sheut.release(world), "A recarga vale mesmo acertando")
	# Sem golpe, a marca dura 3 s.
	await create_timer(2.2).timeout
	_check(voice.has_meta(Sheut.MARK), "A marca ainda vale aos 2,5 s")
	await create_timer(1.0).timeout
	_check(not voice.has_meta(Sheut.MARK), "A marca acaba depois de 3 s")
	_check(sheut.cooldown > 1.5 and sheut.cooldown < 3.2, "Recarga de 6 s (%.2f)" % sheut.cooldown)
	# O golpe gasta a marca: +50%, sem somar com o Eclipse (×1,15).
	_check(Sheut.spend_mark(20, 23, voice) == 23, "Sem marca, vale o Eclipse")
	voice.set_meta(Sheut.MARK, 0.0)
	_check(Sheut.spend_mark(20, 23, voice) == 30 and not voice.has_meta(Sheut.MARK), "Com as duas vale a maior, e a marca se gasta")
	player.global_position = home + Vector2(20, 0)
	await physics_frame
	voice.health = 500
	player._damage_enemy(voice, 20, false, player.global_position)
	var plain := 500 - voice.health
	voice.health = 500
	voice.set_meta(Sheut.MARK, 0.0)
	player._damage_enemy(voice, 20, false, player.global_position)
	var marked := 500 - voice.health
	voice.health = 500
	player._damage_enemy(voice, 20, false, player.global_position)
	_check(plain > 0 and absi(marked - roundi(plain * 1.5)) <= 1 and 500 - voice.health == plain, "Golpe marcado rende +50%% uma vez só (%d, %d, %d)" % [plain, marked, 500 - voice.health])
	# Errar custa a mesma recarga, e a parede segura a sombra.
	await _wait_cooldown()
	player.global_position = home + Vector2(-70, 0)
	player.facing = Vector2.RIGHT
	await physics_frame
	_check(Sheut.release(world), "Lança de novo, com um pilar entre os dois")
	_check(sheut._cast_step.length() < 40.0, "A peça sólida segura a sombra (%.1f px)" % sheut._cast_step.length())
	await create_timer(.5).timeout
	_check(not voice.has_meta(Sheut.MARK) and sheut.state == Sheut.State.IDLE and sheut.cooldown > 5.0, "Errou: sem marca, recarga cheia")
	_check(player.controls_enabled, "Errou: o corpo está livre")
	world.store.data["defeated"].erase("irmas_do_eco")
	voice.health = life
	voice.state = VeilEnemy.State.WAIT
	voice.global_position = home
	voice.set_physics_process(true)
	await _wait_cooldown()


# ---------------------------------------------------------------- 5: caderno e torre

func _test_pause_and_tower() -> void:
	await _reset_lever()
	await _release_to_lever()
	await _tap("interact")
	_check(sheut.state == Sheut.State.PROMISE, "Promessa aberta para o caderno")
	var left: float = sheut.promise_left
	world.hud.show_overlay("pause")
	Engine.time_scale = 4.0
	await create_timer(20.0).timeout
	Engine.time_scale = 1.0
	_check(absf(sheut.promise_left - left) < .001, "Caderno aberto por 20 s: o tempo da promessa não anda (%.2f → %.2f)" % [left, sheut.promise_left])
	world.hud.show_overlay("")
	paused = false
	var tower: PortInteractable = null
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "well_rest": tower = item
	var checkpoint: String = world.store.data["checkpoint"]
	var on_disk := FileAccess.file_exists(world.store.path)
	_check(tower != null and not world._rest_at_shrine(tower), "A torre recusa meditar com promessa aberta")
	_check(world.store.data["checkpoint"] == checkpoint and FileAccess.file_exists(world.store.path) == on_disk, "A recusa não grava nada")
	_check(world.hud.message == Sheut.WAITING, "Texto da recusa: %s" % world.hud.message)
	sheut.promise_left = .05
	await _wait_idle(1.0)
	await _wait_cooldown()


## Item 3: um texto aberto (o mesmo show_dialog das inscrições) pausa a árvore; a promessa não
## vence atrás dele, e V não solta a sombra com ele aberto.
func _test_dialog_in_promise() -> void:
	await _reset_lever()
	await _release_to_lever()
	await _tap("interact")
	_check(sheut.state == Sheut.State.PROMISE, "Promessa aberta para o texto")
	var left: float = sheut.promise_left
	var at: Vector2 = world.player.global_position
	world.hud.show_dialog("Uma inscrição", "Texto de teste.")
	_check(world.hud.overlay == "dialog" and paused, "O texto abre e pausa")
	Engine.time_scale = 4.0
	await create_timer(Sheut.PROMISE_SECONDS + 2.0).timeout
	Engine.time_scale = 1.0
	_check(absf(sheut.promise_left - left) < .001 and sheut.state == Sheut.State.PROMISE, "Texto aberto por 14 s: a promessa não anda (%.2f → %.2f)" % [left, sheut.promise_left])
	_check(world.player.global_position.distance_to(at) < .5 and gate.opened, "Nem teleporte nem grade fechada atrás do texto")
	world.hud.show_overlay("")
	paused = false
	sheut.promise_left = .05
	await _wait_idle(1.0)
	await _wait_cooldown()
	_place(BODY)
	await _frames(2)
	world.hud.show_dialog("Uma inscrição", "Texto de teste.")
	said.clear()
	Input.action_press(Sheut.ACTION)
	await _frames(3)
	Input.action_release(Sheut.ACTION)
	_check(sheut.state == Sheut.State.IDLE and said.is_empty(), "V com o texto aberto não faz nada")
	_check(not Sheut.release(world) and sheut.refusal() == Sheut.SILENT, "Com o texto aberto, a sombra recusa em silêncio")
	world.hud.show_overlay("")
	paused = false
	await _frames(2)
	_check(world.player.controls_enabled and sheut.state == Sheut.State.IDLE, "Fechado o texto, nada ficou preso")
	# Item 4: parado, o anel e o fio não redesenham todo quadro.
	_check(not sheut._ring.is_processing() and not sheut._tether.is_processing(), "Sheut parado: anel e fio dormem")


# ---------------------------------------------------------------- 12: só a torre grava

func _disk() -> String:
	return FileAccess.get_file_as_string(world.store.path) if FileAccess.file_exists(world.store.path) else ""


func _test_disk() -> void:
	await _reset_lever()
	var before := _disk()
	await _release_to_lever()
	await _tap("interact")
	await _body_pulls()
	_check("qa_sheut_alavanca" in world.store.data["collected"], "Cumprida de novo, para gravar")
	_check(_disk() == before, "Cumprir a promessa não toca no disco")
	var tower: PortInteractable = null
	for item in get_nodes_in_group("interactables"):
		if item.item_id == "well_rest": tower = item
	world.player.global_position = tower.position + Vector2(0, 20)
	_check(world._rest_at_shrine(tower), "Sem promessa, a torre medita")
	world.hud.show_overlay("")
	paused = false
	await _frames(3)
	_check(_disk() != before, "A torre grava")
	var reopened := DemoSaveStore.new(world.store.path)
	reopened.load_progress()
	_check(reopened.loaded_existing and reopened.data.get("souls") == ["ren", "sheut"], "O save com souls = [ren, sheut] abre (%s)" % [reopened.data.get("souls")])
	_check("qa_sheut_alavanca" in reopened.data["collected"] and "cata_sheut" in reopened.data["collected"], "O ID cumprido e cata_sheut estão no disco")
	await _wait_cooldown()


# ---------------------------------------------------------------- 4: morte na promessa

func _test_death_in_promise() -> void:
	await _reset_lever()
	world.store.data["fragments"] = 4
	await _release_to_lever()
	await _tap("interact")
	var start: Vector2 = sheut.start
	_steer(Vector2(0, 1))
	await create_timer(.8).timeout
	_keys_up()
	_check(gate.opened and _tile(world.player.global_position).y > GRADE[0].y, "O corpo está do outro lado da grade aberta")
	world.player.receive_hit(99999, world.player.global_position + Vector2(10, 0))
	await _frames(2)
	_check(world.player.dead and sheut.state == Sheut.State.IDLE and not gate.opened, "Morte na promessa: a grade fecha")
	var shade: Variant = world.store.data.get("shade")
	_check(shade is Dictionary and Vector2(shade["x"], shade["y"]).distance_to(start) <= 1.0, "A sombra da morte fica no ponto de partida (%s)" % [shade])
	await create_timer(1.9).timeout
	_check(not world.player.dead and world.player.controls_enabled and not world.respawning, "Depois de renascer, os controles voltam ligados")
	_check(world.player.global_position.distance_to(start) > 40.0, "Sem teleporte ao ponto de partida: renasce na torre")
	_check(_camera().position == sheut._camera_base, "A câmera está no lugar depois de renascer")