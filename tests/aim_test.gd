extends SceneTree
## Mira nova (28/12/2026): o golpe sai para a marca em qualquer ritmo de clique, o corpo segue a mira ou o passo,
## a ajuda corrige no máximo 20 graus, as escolhas dos Ajustes ficam guardadas e o ponteiro some no jogo.
const Main = preload("res://scenes/boot/main.tscn")
const Prefs = preload("res://scripts/core/aim_prefs.gd")
const Aim = preload("res://scripts/actors/player_aim.gd")
const View = preload("res://scripts/actors/senu_3d2d_view.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: _run.call_deferred()

func check(value: bool, caption: String) -> void:
	checks += 1
	if not value:
		failures.append(caption)
		push_error(caption)

func click(player: SenuPlayer, target: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = player.get_viewport().get_canvas_transform() * target
	player._unhandled_input(event)

func press(player: SenuPlayer, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	player._unhandled_input(event)

## Anda para a direita clicando à esquerda; devolve [golpes, golpes para o lado errado].
func rhythm(player: SenuPlayer, period: float, weapon: int) -> Array[int]:
	player.reset_at(Vector2.ZERO)
	player.weapon_unlocked[weapon] = true
	player.equip_weapon(weapon)
	Input.action_press("move_right")
	var result: Array[int] = [0, 0]
	var before := 0.0
	var next := .1
	for tick in range(300):
		player.aim.forced = player.global_position + Vector2(-60, 0)
		if tick / 60.0 >= next:
			next += period
			click(player, player.aim.forced)
		await physics_frame
		if player.attack_timer > before + .001:
			result[0] += 1
			if player._attack_direction.x > -.9: result[1] += 1
		before = player.attack_timer
	Input.action_release("move_right")
	return result

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	load("res://scripts/core/input_bindings.gd").install()
	Prefs.set_modern(true)
	Prefs.body = "mira"
	Prefs.mark = "selo"
	Prefs.assist = true
	var stage := Node2D.new()
	root.add_child(stage)
	var player := SenuPlayer.new()
	stage.add_child(player)
	await physics_frame
	check(not player.aim.active, "Sem mexer o mouse, a mira do mouse fica desligada")
	for weapon in [0, 1, 2]:
		for period in [.15, .20, .32]:
			var result := await rhythm(player, period, weapon)
			check(result[0] >= 5 and result[1] == 0, "Arma %d, clique a cada %.2f s: %d de %d golpes erraram o lado" % [weapon, period, result[1], result[0]])
	await _body(player)
	await _keyboard(player)
	await _assist(player, stage)
	_steps(player)
	stage.queue_free()
	await process_frame
	await _world()
	print("AIM checks=%d failures=%d %s" % [checks, failures.size(), failures])
	quit(0 if failures.is_empty() else 1)

func _settle(player: SenuPlayer, at: Vector2, frames := 40) -> void:
	for tick in range(frames):
		player.aim.forced = player.global_position + at
		await physics_frame

func _body(player: SenuPlayer) -> void:
	player.reset_at(Vector2.ZERO)
	player.equip_weapon(0)
	Input.action_press("move_right")
	await _settle(player, Vector2(-60, 0))
	check(player.facing.x < -.99 and player.velocity.x > 60.0, "O corpo segue a mira: recua olhando para a marca")
	check(player._view_3d2d.sample(player)["clip"] == "passo_costas" and player._view_3d2d.current_direction == 4, "Recuando usa o passo de costas")
	await _settle(player, Vector2(0, -60))
	check(player._view_3d2d.sample(player)["clip"] == "passo_direita", "Olhando para cima e andando para a direita usa o passo para a direita")
	await _settle(player, Vector2(0, 60))
	check(player._view_3d2d.sample(player)["clip"] == "passo_esquerda", "Olhando para baixo e andando para a direita usa o passo para a esquerda")
	await _settle(player, Vector2(60, 0))
	check(player._view_3d2d.sample(player)["clip"] == "andar", "Andando para a marca usa a caminhada de sempre")
	Input.action_press("sprint")
	await _settle(player, Vector2(-60, 0))
	check(player.facing.x > .99 and player.is_sprinting, "Correndo, o corpo vai para onde corre")
	Input.action_release("sprint")
	Prefs.body = "passo"
	await _settle(player, Vector2(-60, 0))
	check(player.facing.x > .99, "O corpo segue o passo quando essa é a escolha")
	click(player, player.aim.forced)
	await _settle(player, Vector2(-60, 0), 6)
	check(player.facing.x < -.99 and player._attack_direction.x < -.99, "Seguindo o passo, o golpe vira para a marca e fica nela")
	Prefs.body = "mira"
	Input.action_release("move_right")
	await _settle(player, Vector2(-60, 0))
	for action in ["heavy", "parry"]:
		await _settle(player, Vector2(0, -60), 60)
		if action == "heavy": press(player, KEY_F)
		else: press(player, KEY_K)
		check(player.facing.y < -.99, action + " pelo teclado também usa a marca")

func _keyboard(player: SenuPlayer) -> void:
	await _settle(player, Vector2(-60, 0), 60)
	player._unhandled_input(InputEventMouseMotion.new())
	press(player, KEY_J)
	check(player.aim.active, "J logo depois de mexer o mouse ainda usa a marca")
	await _settle(player, Vector2(-60, 0), 200)
	Input.action_press("move_down")
	press(player, KEY_J)
	check(not player.aim.active, "J com o mouse parado há 3 s passa para o teclado")
	await _settle(player, Vector2(-60, 0), 60)
	check(player.facing.y > .99, "No teclado, o corpo volta a seguir o passo")
	press(player, KEY_J)
	check(player._attack_direction.y > .99, "No teclado, o golpe sai para o passo")
	Input.action_release("move_down")
	var motion := InputEventMouseMotion.new()
	player._unhandled_input(motion)
	check(player.aim.active, "Mexer o mouse traz a marca de volta")

func _assist(player: SenuPlayer, stage: Node2D) -> void:
	player.reset_at(Vector2.ZERO)
	var enemy := VeilEnemy.new()
	enemy.target = player
	enemy.position = Vector2(50, 0)
	stage.add_child(enemy)
	enemy.set_physics_process(false)
	await physics_frame
	var chest := Vector2(50, -18)
	check(Aim.enemy_at(player, chest) == enemy, "Apontar para o peito escolhe o inimigo")
	check(absf(Aim.assisted(player, chest, Vector2.LEFT).angle()) < deg_to_rad(8), "A ajuda leva o golpe para os pés dele")
	for degrees in range(0, 360, 15):
		var direction := Vector2.from_angle(deg_to_rad(degrees))
		var at := Vector2(direction.x, direction.y * .7) * 120
		var turned := absf(rad_to_deg(Aim.assisted(player, at, Vector2.LEFT).angle_to(direction)))
		check(turned <= 20.01, "Ajuda de %.1f graus apontando a %d" % [turned, degrees])
		if degrees >= 30 and degrees <= 330: check(turned < .01, "Longe do inimigo a mira é toda do jogador (%d)" % degrees)
	Prefs.assist = false
	check(is_equal_approx(Aim.assisted(player, chest, Vector2.LEFT).angle(), Aim.metric(chest).angle()), "Desligada, a ajuda não mexe na direção")
	Prefs.assist = true
	enemy.queue_free()
	await physics_frame

func _steps(player: SenuPlayer) -> void:
	for group in ["espada", "leve", "pesada"]:
		for step in View.STEPS:
			var atlas := View.find(group, step)
			check(not atlas.is_empty(), group + " tem o clipe " + step)
			if step == "andar" or atlas.is_empty(): continue
			var sheet = View.sheet(atlas)
			check(sheet.clips[step]["passada"] > 20.0, group + " " + step + " traz a passada")
			for direction in range(8):
				for index in range(8):
					var region: Rect2 = sheet.cel(step, direction, index)[0]
					if region.size.y < 30 or region.end.x > sheet.atlas.get_width() or region.end.y > sheet.atlas.get_height():
						check(false, "%s %s quadro %d/%d fora do atlas" % [group, step, direction, index])

func _world() -> void:
	var world = Main.instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var hud = world.hud
	var cursor = world.get_node("GameCursor")
	var mark = world.actors.get_node("AimMark")
	hud.show_overlay("")
	world.player.controls_enabled = true
	world.player.aim.mouse_used()
	check(mark.shown(), "A marca aparece durante o jogo")
	check(cursor.wanted_mode() == Input.MOUSE_MODE_CONFINED_HIDDEN, "Jogando, o ponteiro some e fica preso na janela")
	hud.show_overlay("settings")
	check(not mark.shown() and cursor.wanted_mode() == Input.MOUSE_MODE_VISIBLE, "No caderno a marca some e a pena aparece")
	var book = hud.get_node("PauseNotebook")
	for pick in [["body", 1, "passo"], ["mark", 1, "graos"], ["mark", 2, "pes"], ["assist", 1, false]]:
		book.get_node("NotebookAim_%s_%d" % [pick[0], pick[1]]).pressed.emit()
		check(Prefs.value(pick[0]) == pick[2], "Ajustes trocam %s" % pick[0])
	Prefs.body = "mira"
	Prefs.mark = "selo"
	Prefs.assist = true
	hud._read_preferences()
	check(Prefs.body == "passo" and Prefs.mark == "pes" and not Prefs.assist, "As escolhas ficam guardadas")
	for pick in ["body", "mark", "assist"]: book.get_node("NotebookAim_%s_0" % pick).pressed.emit()
	hud.show_overlay("")
	world.opening_active = true
	check(not mark.shown() and cursor.wanted_mode() == Input.MOUSE_MODE_HIDDEN, "Nas cenas não há marca nem ponteiro")
	world.opening_active = false
	world.house_busy = true
	hud.show_overlay("tower")
	check(cursor.wanted_mode() == Input.MOUSE_MODE_HIDDEN, "Na viagem entre torres não há ponteiro")
	hud.show_overlay("")
	world.house_busy = false
	cursor._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(cursor.wanted_mode() == Input.MOUSE_MODE_VISIBLE, "Alt+Tab solta o mouse")
	world.queue_free()
	await process_frame
