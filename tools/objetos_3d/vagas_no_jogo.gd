extends SceneTree
## Uma captura de cada vaga (jogo real em --qa): os barcos parados do cais e os dois mercantes atracados,
## 2x nearest, Senu em pé ao lado. Saída: qa/objetos_3d/vagas_r1.png.
## Uso: godot --path . --script res://tools/objetos_3d/vagas_no_jogo.gd -- --qa [--saida=nome]
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const VIEW := Vector2i(300, 200)
const ZOOM := 2
var world: Node2D
var sub: SubViewport
var label: Label

func _init() -> void:
	_run.call_deferred()

func _shot(center: Vector2, text: String) -> Image:
	label.text = text
	for i in 8:
		sub.canvas_transform = Transform2D(0, Vector2(ZOOM, ZOOM), 0, Vector2(VIEW * ZOOM) * .5 - center.round() * ZOOM)
		await process_frame
	await RenderingServer.frame_post_draw
	return sub.get_texture().get_image()

func _run() -> void:
	var out := "vagas_r1"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--saida="): out = arg.trim_prefix("--saida=")
	world = MainScene.instantiate()
	root.add_child(world)
	for i in 3: await process_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"): enemy.queue_free()
	sub = SubViewport.new()
	sub.size = VIEW * ZOOM
	sub.world_2d = world.world_view.world_2d
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(sub)
	var layer := CanvasLayer.new()
	sub.add_child(layer)
	var band := ColorRect.new()
	band.color = Color(0.06, 0.09, 0.1, 0.82)
	band.size = Vector2(VIEW.x * ZOOM, 30)
	layer.add_child(band)
	label = Label.new()
	label.position = Vector2(10, 3)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("f2dfb0"))
	layer.add_child(label)
	var shots: Array = []
	await process_frame
	var boats: Array = world.actors.get_children().filter(func(n): return is_instance_valid(n) and n is PortProp and n.kind == "boat")
	for node in boats:
		if true:
			var art := Objetos3D.boat_art(node)
			var at: Vector2 = node.global_position + art[1]
			world.player.global_position = at + Vector2(-110, -10)
			shots.append(await _shot(at + Vector2(0, -50), "Barco parado %s — %s" % [str(Layout.unproject(node.global_position).snapped(Vector2(.1, .1))), art[0]]))
	for ship in get_nodes_in_group("trade_ships"):
		for i in 4000:
			if ship.state == "docked": break
			ship.advance(.25)
		ship.dock_time = 9999.0
		ship.queue_redraw()
		world.player.global_position = ship.global_position + Vector2(-110, -10)
		shots.append(await _shot(ship.global_position + Vector2(0, -50), "Mercante %s atracado — navio_%s" % [ship.ship_id, ship.heading]))
	var w := VIEW.x * ZOOM
	var h := VIEW.y * ZOOM
	var rows := int(ceil(shots.size() / 2.0))
	var sheet := Image.create(w * 2 + 6, (h + 6) * rows - 6, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("0e1416"))
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % 2) * (w + 6), (i / 2) * (h + 6)))
	sheet.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/%s.png" % out))
	print("VAGAS ", shots.size())
	quit()
