extends SceneTree
## Câmera perto das três saídas do norte (scripts/world/camera_norte.gd): sobe até 120 px aos poucos, em pixels inteiros,
## volta em diálogo, com inimigo atento e com os sinos tocando, e soma com o tremor sem apagar o offset de ninguém.
const Main = preload("res://scenes/boot/main.tscn")
const CameraNorte = preload("res://scripts/world/camera_norte.gd")
var checks := 0
var failures: Array[String] = []
var world
var node
var camera: Camera2D
var biggest := 0.0
var broken := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)
		push_error(text)

## Avança o tempo do nó à mão, a 60 quadros por segundo, e guarda o maior salto de um quadro para o outro.
func _advance(seconds: float) -> void:
	for k in int(seconds * 60.0):
		var before := camera.offset.y
		node._process(1.0 / 60.0)
		biggest = maxf(biggest, absf(camera.offset.y - before))
		if camera.offset.y != roundf(camera.offset.y): broken += 1

func _run() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(1)
		return
	world = Main.instantiate()
	root.add_child(world)
	for k in 4: await process_frame
	node = world.layout.find_child("CameraNorte", true, false)
	check(node != null, "a câmera do norte está no mundo")
	if node == null:
		quit(1)
		return
	camera = world.player.get_node("IsometricCamera")
	world.hud.show_overlay("")
	node.set_process(false)
	world.set_process(false)
	world.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.state = VeilEnemy.State.WAIT
	world.player.set_physics_process(false)
	world.player.controls_enabled = true
	# Longe das saídas, nada muda: Mercado, Primeira Palavra, sinos do puzzle e cais.
	for tile in [Vector2(22, 0), Vector2(-3, -5), Vector2(22, -30), Vector2(27, -30), Vector2(25, -26), Vector2(4, 24)]:
		check(CameraNorte.goal_at(PortLayout.iso(tile)) < .5, "câmera de sempre em %s" % tile)
	for exit: Vector2 in CameraNorte.EXITS:
		check(PortLayout.tile_catalog().has(Vector2i(exit.round())), "a saída %s fica em chão que se pisa" % exit)
		check(is_equal_approx(CameraNorte.goal_at(PortLayout.iso(exit)), CameraNorte.RISE), "alto na saída %s" % exit)
		# Chega andando e volta: sem degrau, com inteiros, e termina onde começou.
		var far := PortLayout.iso(exit) + Vector2(0, 260)
		world.player.global_position = far
		_advance(3.0)
		check(camera.offset.y == 0.0, "embaixo antes de chegar em %s" % exit)
		biggest = 0.0
		for way in [1, -1]:
			for k in 130:
				world.player.global_position = far.lerp(PortLayout.iso(exit), k / 129.0 if way == 1 else 1.0 - k / 129.0)
				_advance(1.0 / 60.0)
			_advance(3.0)
			check(is_equal_approx(camera.offset.y, -CameraNorte.RISE if way == 1 else 0.0), "%s em %s: %s" % ["sobe" if way == 1 else "volta", exit, camera.offset.y])
		check(biggest <= 4.0, "sem degrau em %s: maior passo %s px por quadro" % [exit, biggest])
	check(broken == 0, "a câmera anda sempre em pixels inteiros")
	var spot := PortLayout.iso(CameraNorte.EXITS[1])
	world.player.global_position = spot
	_advance(3.0)
	check(camera.offset.y == -120.0, "no alto junto da caravana")
	biggest = 0.0
	# Diálogo.
	world.hud.show_dialog("Teste", "Uma fala qualquer.")
	_advance(3.0)
	check(camera.offset.y == 0.0, "volta com um diálogo aberto")
	world.hud.show_overlay("")
	_advance(.5)
	check(camera.offset.y == 0.0, "espera um pouco antes de subir de novo")
	_advance(4.0)
	check(camera.offset.y == -120.0, "sobe de novo depois do diálogo")
	# Menu: nada se mexe por trás.
	world.hud.show_overlay("pause")
	_advance(1.0)
	check(camera.offset.y == -120.0, "parada com o caderno aberto")
	world.hud.show_overlay("")
	# Inimigo atento.
	var enemy = get_nodes_in_group("enemies").filter(func(item): return item is VeilEnemy and not item.is_boss)[0]
	enemy.global_position = spot + Vector2(150, 60)
	enemy.state = VeilEnemy.State.CHASE
	_advance(3.0)
	check(camera.offset.y == 0.0, "volta com inimigo atento por perto")
	enemy.state = VeilEnemy.State.WAIT
	_advance(5.0)
	check(camera.offset.y == -120.0, "sobe quando ele desiste")
	# Puzzle dos Três Sinos em andamento.
	world.store.data["puzzles"]["bells"] = ["moon"]
	_advance(3.0)
	check(camera.offset.y == 0.0, "volta com os sinos tocando")
	world.store.data["puzzles"]["bells"] = []
	# Cena que tira o controle.
	_advance(5.0)
	world.player.controls_enabled = false
	_advance(3.0)
	check(camera.offset.y == 0.0, "volta quando o Senu não está no controle")
	world.player.controls_enabled = true
	_advance(5.0)
	check(biggest <= 4.0, "nenhuma dessas voltas dá salto: %s px" % biggest)
	# O tremor soma e desconta a parte dele: a daqui continua inteira.
	camera.offset += Vector2(3, -2)
	_advance(1.0)
	check(camera.offset == Vector2(3, -122), "convive com o tremor: %s" % camera.offset)
	camera.offset -= Vector2(3, -2)
	# Renascer longe corta direto, sem a câmera passear.
	world.player.global_position = PortLayout.iso(Vector2(22, 0))
	node._process(1.0 / 60.0)
	check(camera.offset == Vector2.ZERO, "renascer longe zera na hora: %s" % camera.offset)
	print("CAMERA NORTE CHECKS: %d passed=%d failures=%s" % [checks, checks - failures.size(), failures])
	quit(0 if failures.is_empty() else 1)
