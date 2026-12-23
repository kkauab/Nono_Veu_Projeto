extends SceneTree
## Barcos no jogo real (só captura, nada salvo): quatro recortes do mundo em --qa, em tamanho de jogo,
## e quadros para o GIF. Rode duas vezes: com -- --objetos-antigos grava os painéis "antes"; sem ele,
## grava os "depois" e monta qa/objetos_3d/barcos_no_jogo_r1.png (antes à esquerda, depois à direita).
## Uso: godot --path . --script res://tools/objetos_3d/barcos_no_jogo.gd -- --qa [--objetos-antigos] [--quadros]
## --quadros: grava qa/objetos_3d/barcos_gif/f_###.png (navio chegando e atracando, depois o Senu remando).

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const OUT := "res://qa/objetos_3d/barcos_no_jogo/"
const SIZE := Vector2i(480, 270)
const ZOOM := 2

var world: Node2D
var sub: SubViewport
var look_at := Vector2.ZERO


func _init() -> void:
	_run.call_deferred()


func _shot(frames := 8) -> Image:
	if sub == null:
		sub = SubViewport.new()
		sub.size = SIZE
		sub.world_2d = world.world_view.world_2d
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		root.add_child(sub)
	for i in frames:
		sub.canvas_transform = Transform2D(0, Vector2(SIZE) * .5 - look_at.round())
		await process_frame
	await RenderingServer.frame_post_draw
	return sub.get_texture().get_image()


func _ship(id: String) -> Node:
	for ship in get_nodes_in_group("trade_ships"):
		if ship.ship_id == id:
			return ship
	return null


func _dock(ship: Node) -> void:
	for i in 4000:
		if ship.state == "docked":
			return
		ship.advance(.25)


func _save(img: Image, name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--qa" in args:
		print("NOTE needs -- --qa")
		quit(1)
		return
	var tag := "antes" if "--objetos-antigos" in args else "depois"
	world = MainScene.instantiate()
	root.add_child(world)
	for i in 3:
		await process_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	if "--quadros" in args:
		await _frames()
		quit()
		return
	# 1) Barcos parados do cais do Mercado.
	world.player.position = Layout.iso(Vector2(13, 1.5))
	look_at = Layout.iso(Vector2(11.5, 4.2))
	_save(await _shot(), tag + "_1_cais")
	# 2) e 3) Navios mercantes atracados.
	var panels := 1
	for id in ["embarcadouro", "cobre"]:
		var ship := _ship(id)
		if ship == null:
			continue
		_dock(ship)
		ship.queue_redraw()
		look_at = ship.position + Vector2(0, -40)
		world.player.position = ship.position + Vector2(-140, -120)
		panels += 1
		_save(await _shot(), "%s_%d_%s" % [tag, panels, id])
	# 4) O barco do Senu com ele remando.
	var boat: Node2D = world.boat
	boat.rider = world.player
	boat.rowing = true
	world.player.visible = false
	look_at = boat.global_position + Vector2(0, -20)
	_save(await _shot(20), tag + "_4_barco_senu")
	boat.rider = null
	boat.rowing = false
	world.player.visible = true
	print("BARCOS painéis ", tag)
	if tag == "depois":
		_compose()
	quit()


func _compose() -> void:
	var names := ["1_cais", "2_embarcadouro", "3_cobre", "4_barco_senu"]
	var w := SIZE.x * ZOOM
	var h := SIZE.y * ZOOM
	var sheet := Image.create(w * 2 + 4, (h + 4) * names.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("14252c"))
	for row in names.size():
		for col in 2:
			var path := ProjectSettings.globalize_path(OUT + ["antes", "depois"][col] + "_" + names[row] + ".png")
			if not FileAccess.file_exists(path):
				continue
			var img := Image.load_from_file(path)
			img.resize(w, h, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(col * (w + 4), row * (h + 4)))
	sheet.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/barcos_no_jogo_r1.png"))
	print("BARCOS barcos_no_jogo_r1.png ", sheet.get_size())


## Quadros do GIF: o navio do embarcadouro chegando de vela aberta, encostando de lado e recolhendo a
## vela; depois o Senu remando em volta. 12 quadros por segundo de jogo.
func _frames() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/objetos_3d/barcos_gif/"))
	var ship := _ship("embarcadouro")
	ship.set_physics_process(false)
	# Volta o ciclo para o começo da chegada.
	ship._set_state("arriving")
	ship.position = ship.arrive[0]
	var berth: Vector2 = ship.arrive[ship.arrive.size() - 1]
	var count := 0
	var tail := 0
	while tail < 24 and count < 400:
		if ship.position.distance_to(berth) > 300.0 and ship.state == "arriving":
			ship.advance(1.0)
			continue
		ship.advance(.6)
		look_at = berth + Vector2(0, -50)
		world.player.position = berth + Vector2(-150, -130)
		var img: Image = await _shot(2)
		img.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/barcos_gif/f_%03d.png" % count))
		count += 1
		if ship.state == "docked":
			tail += 1
	var boat: Node2D = world.boat
	boat.rider = world.player
	world.player.visible = false
	var start := boat.global_position
	for i in 36:
		boat.rowing = true
		boat.stroke = fposmod(i / 9.0, 1.0)
		boat.heading = PI * .75 + i * TAU / 36.0
		boat.global_position = start + Vector2(cos(i * TAU / 36.0) * 30, sin(i * TAU / 36.0) * 15)
		look_at = start + Vector2(0, -20)
		var img: Image = await _shot(2)
		img.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/barcos_gif/f_%03d.png" % count))
		count += 1
	print("BARCOS quadros ", count)
