extends SceneTree
## Cena do cais viva (lote 2), SÓ PARA O GIF: nada disto entra no jogo nem muda arquivo do jogo.
## Mundo real em --qa: o navio do embarcadouro chega e atraca de lado, a prancha desce do convés até o
## cais, marinheiros descem com fardos, deixam na pilha do cais, pegam outro fardo da pilha de embarque,
## sobem pela prancha e somem no porão; a prancha sobe e o navio parte.
## Moradores com carga: qa/personagens_3d2d/moradores/carga_v1/ (marinheiro_carga.png/.json; fardo de
## exemplo_fardo.png/.json). Formato: quadros [x, y, w, h, dx, dy] a partir do pivô (pés); "carga" = ponto
## entre as mãos; "carga_na_frente" = ordem de desenho; "quadro_contato" = quando a carga sai/chega ao chão.
## Uso: godot --path . --script res://tools/objetos_3d/cais_vivo.gd -- --qa
## Saída: qa/objetos_3d/cais_vivo_quadros/f_###.png (montar_gif_cais.py monta o GIF).

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const CARGA := "res://qa/personagens_3d2d/moradores/carga_v1/"
const OUT := "res://qa/objetos_3d/cais_vivo_quadros/"
const VIEW := Vector2i(320, 200)
const ZOOM := 2
const DT := 0.16           # tempo de jogo por quadro do GIF (10 qps no GIF: ~1,6x)
const SPEED := 34.0        # px por segundo andando com carga (passo_px_por_ciclo / duração)
const SAILORS := 3

var world: Node2D
var sub: SubViewport
var look := Vector2.ZERO
var count := 0


## Fardo (exemplo_fardo.png): quadro por direção, [x, y, w, h, dx, dy] a partir do ponto de carga.
class Fardo:
	static var texture: Texture2D
	static var frames := {}

	static func draw(canvas: CanvasItem, at: Vector2, dir: int) -> void:
		var f: Array = frames[str(dir)]
		canvas.draw_texture_rect_region(texture, Rect2(at + Vector2(f[4], f[5]), Vector2(f[2], f[3])), Rect2(f[0], f[1], f[2], f[3]))


## Pilha de fardos no cais.
class Pile extends Node2D:
	var amount := 0
	var dir := 1

	func _draw() -> void:
		for i in amount:
			var row := i / 3
			var col := i % 3
			Fardo.draw(self, Vector2((col - 1) * 9 + row * 4, -row * 9 + col * 2), dir)


## Prancha de tábuas do convés (top) até o cais (bottom); `down` 0 = recolhida, 1 = no cais.
class Plank extends Node2D:
	var top := Vector2.ZERO
	var bottom := Vector2.ZERO
	var down := 0.0

	func end() -> Vector2:
		var raised := top + (bottom - top).normalized() * 18.0 + Vector2(0, -22)
		return raised.lerp(bottom, down)

	func _draw() -> void:
		var a := top - position
		var b := end() - position
		var n := (b - a).orthogonal().normalized() * 5.0
		draw_colored_polygon(PackedVector2Array([a - n, a + n, b + n, b - n]), Color("6b4a2c"))
		draw_line(a - n, b - n, Color("3a2716"), 1.0)
		draw_line(a + n, b + n, Color("8a6440"), 1.0)
		var steps := int((b - a).length() / 5.0)
		for k in range(1, steps):
			var p := a.lerp(b, float(k) / steps)
			draw_line(p - n * .9, p + n * .9, Color("4a3220"), 1.0)


## Marinheiro com carga: anda carregando, põe no chão, pega e some no porão.
class Porter extends Node2D:
	static var texture: Texture2D
	static var data := {}
	var route: Array = []      # passos: ["andar", ponto] | ["colocar", dir, pilha] | ["pegar", dir, pilha] | ["sumir"]
	var step := 0
	var clip := "carga_andar"
	var dir := 2
	var clock := 0.0
	var carrying := true
	var done := false
	var on_ground_fardo := Vector2.INF

	func advance(dt: float) -> void:
		if done or step >= route.size():
			return
		var job: Array = route[step]
		match job[0]:
			"andar":
				clip = "carga_andar"
				var target: Vector2 = job[1]
				var offset := target - position
				var travel := SPEED * dt
				if offset.length() > .5:
					dir = posmod(int(round(offset.angle() / (PI / 4.0))), 8)
				clock += dt
				if offset.length() <= travel:
					position = target
					step += 1
				else:
					position += offset.normalized() * travel
			"colocar", "pegar":
				if clip != "carga_" + job[0]:
					clip = "carga_" + job[0]
					clock = 0.0
					dir = job[1]
				clock += dt
				var info: Dictionary = data["clipes"][clip]
				var pile: Pile = job[2]
				if job[0] == "colocar" and carrying and clock >= float(info["tempo_contato"]):
					carrying = false
					pile.amount += 1
				if job[0] == "pegar" and not carrying and clock >= float(info["tempo_contato"]):
					carrying = true
					pile.amount = maxi(pile.amount - 1, 0)
				if job[0] == "pegar" and clock < float(info["tempo_contato"]):
					carrying = false
				if clock >= float(info["duracao"]):
					clock = 0.0
					step += 1
			"sumir":
				done = true
				visible = false
		queue_redraw()

	func _frame() -> int:
		var info: Dictionary = data["clipes"][clip]
		var frames: Array = info["direcoes"][str(dir)]
		var index := int(clock * 24.0 / 3.0)
		return index % frames.size() if bool(info["loop"]) else mini(index, frames.size() - 1)

	func _draw() -> void:
		var info: Dictionary = data["clipes"][clip]
		var frame := _frame()
		var f: Array = info["direcoes"][str(dir)][frame]
		var hand: Array = info["carga"][str(dir)][frame]
		var front: bool = info["carga_na_frente"][str(dir)]
		if carrying and not front:
			Fardo.draw(self, Vector2(hand[0], hand[1]), dir)
		draw_texture_rect_region(texture, Rect2(Vector2(f[4], f[5]), Vector2(f[2], f[3])), Rect2(f[0], f[1], f[2], f[3]))
		if carrying and front:
			Fardo.draw(self, Vector2(hand[0], hand[1]), dir)


func _init() -> void:
	_run.call_deferred()


func _load_atlas(png: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(CARGA + png)))


func _shot() -> void:
	sub.canvas_transform = Transform2D(0, Vector2(ZOOM, ZOOM), 0, Vector2(VIEW * ZOOM) * .5 - look.round() * ZOOM)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	sub.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "f_%03d.png" % count))
	count += 1


func _ship(id: String) -> Node:
	for ship in get_nodes_in_group("trade_ships"):
		if ship.ship_id == id:
			return ship
	return null


## Primeiro ponto de chão do cais a partir do navio, andando de lado (para onde o costado encosta).
func _pier_edge(from: Vector2, side: Vector2) -> Vector2:
	for k in range(0, 200, 2):
		var p := from + side * k
		if Objetos3D.over_floor(p) and Objetos3D.over_floor(p + side * 14):
			return p
	return from + side * 60


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE needs -- --qa")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for f in DirAccess.get_files_at(ProjectSettings.globalize_path(OUT)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + f))
	Porter.texture = _load_atlas("marinheiro_carga.png")
	Porter.data = JSON.parse_string(FileAccess.get_file_as_string(CARGA + "marinheiro_carga.json"))
	Fardo.texture = _load_atlas("exemplo_fardo.png")
	Fardo.frames = JSON.parse_string(FileAccess.get_file_as_string(CARGA + "exemplo_fardo.json"))
	world = MainScene.instantiate()
	root.add_child(world)
	for i in 3:
		await process_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_process(false)
		enemy.set_physics_process(false)
		enemy.visible = false
	sub = SubViewport.new()
	sub.size = VIEW * ZOOM
	sub.world_2d = world.world_view.world_2d
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(sub)

	var ship := _ship("embarcadouro")
	ship.set_physics_process(false)
	ship._set_state("arriving")
	ship.position = ship.arrive[0]
	var berth: Vector2 = ship.arrive[ship.arrive.size() - 1]
	# Geometria da vaga: o lado do cais, a borda do convés e o primeiro chão do cais.
	var heading: String = ship.berth_heading
	var side := Objetos3D.heading_vector(heading).orthogonal()
	if not Objetos3D.over_floor(_pier_edge(berth, side)) or _pier_edge(berth, side).distance_to(berth) > _pier_edge(berth, -side).distance_to(berth):
		side = -side
	var edge := _pier_edge(berth, side)
	var deck_lift := Vector2(0, -26)
	var rail := berth + side * (edge - berth).length() * .55 + deck_lift
	var hold := berth + deck_lift + Objetos3D.heading_vector(heading) * -12.0
	var foot := edge + side * 6.0
	# Pilhas no cais ao lado do navio, fora da sombra da vela (para a ré, à esquerda na tela).
	var stand := foot + side * 22.0 - Objetos3D.heading_vector(heading) * 62.0
	look = (berth + stand) * .5 + Vector2(0, -18)
	world.player.global_position = stand - Objetos3D.heading_vector(heading) * 40.0 + side * 34.0
	var porter_info: Dictionary = Porter.data["clipes"]["carga_colocar"]
	var drop_dir := 1
	var pick_dir := 3
	var drop := Pile.new()
	drop.position = stand + Vector2(porter_info["carga_no_chao"][str(drop_dir)][0], porter_info["carga_no_chao"][str(drop_dir)][1])
	var pick := Pile.new()
	pick.amount = SAILORS
	pick.position = stand + Vector2(porter_info["carga_no_chao"][str(pick_dir)][0], porter_info["carga_no_chao"][str(pick_dir)][1])
	world.actors.add_child(drop)
	world.actors.add_child(pick)
	var plank := Plank.new()
	plank.top = rail
	plank.bottom = foot
	plank.position = foot
	plank.z_index = 1
	world.actors.add_child(plank)
	plank.visible = false

	# 1) O navio chega: só os últimos ~260 px da rota.
	var guard := 0
	while ship.state != "docked" and guard < 2000:
		guard += 1
		if ship.position.distance_to(berth) > 260.0 and ship.state == "arriving":
			ship.advance(1.0)
			continue
		ship.advance(DT * 1.6)
		ship.queue_redraw()
		await _shot()
	ship.dock_time = 9999.0
	plank.visible = true
	# Com gente no cais atrás do navio, o aparelho fica translúcido e o casco continua opaco (objetos_3d.gd).
	ship.modulate.a = .5
	# 2) A prancha desce.
	for i in 6:
		plank.down = (i + 1) / 6.0
		plank.queue_redraw()
		await _shot()
	# 3) Marinheiros: desce com fardo, deixa, pega outro, sobe e some no porão.
	var porters: Array = []
	for k in SAILORS:
		var p := Porter.new()
		p.position = hold
		p.z_index = 2
		p.visible = false
		var bend := foot + side * 16.0
		p.route = [["andar", rail], ["andar", foot], ["andar", bend], ["andar", stand], ["colocar", drop_dir, drop],
			["pegar", pick_dir, pick], ["andar", bend], ["andar", foot], ["andar", rail], ["andar", hold], ["sumir"]]
		world.actors.add_child(p)
		porters.append(p)
	var t := 0.0
	while not porters.all(func(p): return p.done) and t < 60.0:
		for k in porters.size():
			var p: Porter = porters[k]
			if t >= k * 2.6:
				p.visible = not p.done
				# No convés e na prancha o marinheiro fica na frente do casco; no cais, ordenado com o mundo.
				p.z_index = 2 if p.step <= 1 or p.step >= 8 else 0
				p.advance(DT)
		drop.queue_redraw()
		pick.queue_redraw()
		t += DT
		await _shot()
	# 4) A prancha sobe e o navio parte.
	for i in 6:
		plank.down = 1.0 - (i + 1) / 6.0
		plank.queue_redraw()
		await _shot()
	plank.visible = false
	ship.modulate.a = 1.0
	ship._set_state("astern" if not ship.astern.is_empty() else "leaving")
	for i in 40:
		ship.advance(DT * 1.6)
		ship.queue_redraw()
		await _shot()
	print("CAIS_VIVO quadros ", count, " lado ", side, " borda ", edge)
	quit()
