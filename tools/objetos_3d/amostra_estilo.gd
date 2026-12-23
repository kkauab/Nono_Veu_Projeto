extends SceneTree
## Folha de amostra dos objetos 3D+2D sobre um pedaço real do mapa: antigo em cima, novo embaixo,
## Senu ao lado para a escala e o nome de cada peça. Precisa do Godot com janela e do mundo: -- --qa.
## Uso: godot --path . --script res://tools/objetos_3d/amostra_estilo.gd -- --qa [--onde=x,y]
## Saída: qa/objetos_3d/amostra_estilo.png (600 × 450 do jogo, ampliado 2× = 1200 × 900, nearest).

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Art = preload("res://scripts/world/port_art.gd")
const SenuRemo = preload("res://scripts/world/senu_remo_view.gd")
const Typography = preload("res://scripts/ui/ui_typography.gd")
const PIECES := "res://qa/objetos_3d/pecas/"
const HULL := "res://qa/objetos_3d/casco/"
const SIZE := Vector2i(600, 450)
const ZOOM := 2

var world: Node2D


class Old extends Node2D:
	## Desenha uma peça como o jogo desenha hoje.
	var what := ""
	var arg := 0
	var animals: Texture2D

	func _draw() -> void:
		match what:
			"prop":
				Art.draw_prop(self, ["boat", "warehouse", "crate"][arg])
			"barrel":
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * .72)
				Art.draw_prop(self, "crate")
				draw_set_transform(Vector2.ZERO)
			"remo":
				SenuRemo.draw(self, arg, "remar", 2, Vector2.ZERO)
			"dog":
				draw_texture_rect_region(animals, Rect2(Vector2(-16, -26), Vector2(32, 32)), Rect2(arg * 32, 2 * 32, 32, 32))


class NewRemo extends Node2D:
	var dir := 0
	var fundo: Texture2D
	var borda: Texture2D

	func _draw() -> void:
		var data := SenuRemo.data()
		var info: Dictionary = data["clipes"]["remar"]
		var key := str(dir)
		var base: Array = info["direcoes"][key][2]
		draw_texture(fundo, Vector2(-64, -64))
		_blit(base)
		draw_texture(borda, Vector2(-64, -64))
		var fora: Array = info["fora"][key]
		if fora.size() > 2:
			_blit(fora[2])

	func _blit(rect: Array) -> void:
		if rect.size() < 6:
			return
		draw_texture_rect_region(SenuRemo._atlas, Rect2(Vector2(float(rect[4]), float(rect[5])), Vector2(float(rect[2]), float(rect[3]))),
			Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3])))


func _init() -> void:
	_run.call_deferred()


func _texture(path: String) -> Texture2D:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img != null else null


func _new_piece(parent: Node2D, name: String, at: Vector2) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PIECES + name + ".json"))
	var sprite := Sprite2D.new()
	sprite.texture = _texture(PIECES + name + ".png")
	sprite.centered = false
	sprite.offset = -Vector2(meta["pivot"][0], meta["pivot"][1])
	sprite.position = at
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)


func _old(parent: Node2D, what: String, arg: int, at: Vector2) -> void:
	var node := Old.new()
	node.what = what
	node.arg = arg
	node.animals = load("res://assets/world/animals_v1.png")
	node.position = at
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(node)


func _old_interactable(parent: Node2D, kind: String, item: String, at: Vector2) -> void:
	var node := PortInteractable.new()
	node.kind = kind
	node.item_id = item
	node.position = at
	parent.add_child(node)
	node.remove_from_group("interactables")


func _label(parent: Node2D, text: String, at: Vector2, color := Color("f3d27a")) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_override("font", Typography.body())
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("14252c"))
	label.add_theme_constant_override("outline_size", 0)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(label)


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE needs -- --qa")
		quit(1)
		return
	var where := Vector2(16, -2)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--onde="):
			var p := arg.get_slice("=", 1).split(",")
			where = Vector2(float(p[0]), float(p[1]))
	world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	var centre := Layout.iso(where)
	world.player.position = centre + Vector2(-262, 150)
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	var area := Rect2(centre - Vector2(SIZE) * .5 - Vector2(40, 60), Vector2(SIZE) + Vector2(80, 140))
	for node in world.actors.get_children():
		if node != world.player and node is CanvasItem and node.get("kind") != null and area.has_point(node.position):
			node.visible = false
	var camera: Camera2D = world.player.get_node("IsometricCamera")
	camera.top_level = true
	camera.global_position = centre
	camera.zoom = Vector2.ONE
	camera.reset_smoothing()
	if "--so-chao" in OS.get_cmdline_user_args():
		for i in 30:
			await process_frame
		world.player.visible = false
		await process_frame
		var shot := root.get_texture().get_image().get_region(Rect2i(Vector2i(640, 360) - SIZE / 2, SIZE))
		shot.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/chao.png"))
		print("CHAO ", shot.get_size())
		quit()
		return
	var sheet := Node2D.new()
	sheet.z_index = 50
	sheet.position = centre - Vector2(SIZE) * .5
	world.add_child(sheet)
	world.player.position = sheet.position + Vector2(-400, 900)
	_band(sheet, Vector2(0, 0), SIZE.x)
	_label(sheet, "em cima: ANTIGO   embaixo: NOVO 3D+2D   (escala: Senu nos barcos)", Vector2(6, -2), Color("bdad89"))
	# Linha 1: navio, casa, barco do Senu (2 direções) e Senu de pé.
	var y_old := 140.0
	var y_new := 278.0
	_old(sheet, "prop", 0, Vector2(80, y_old))
	_new_piece(sheet, "navio", Vector2(80, y_new))
	_old(sheet, "prop", 1, Vector2(235, y_old))
	_new_piece(sheet, "casa", Vector2(235, y_new))
	for i in 2:
		var d: int = [2, 10][i]
		var x := 385.0 + i * 95
		_old(sheet, "remo", d, Vector2(x, y_old - 30))
		var remo := NewRemo.new()
		remo.dir = d
		remo.fundo = _texture(HULL + "fundo_%02d.png" % d)
		remo.borda = _texture(HULL + "borda_%02d.png" % d)
		remo.position = Vector2(x, y_new - 40)
		remo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sheet.add_child(remo)
	_band(sheet, Vector2(0, y_new + 2), SIZE.x)
	for item in [["navio", 80], ["casa", 235], ["barco do Senu", 432]]:
		_label(sheet, item[0], Vector2(float(item[1]) - _tw(item[0]) * .5, y_new))
	# Linha 2: caixa, barril, ânfora, sino, alavanca, obelisco, cão.
	var y2_old := 352.0
	var y2_new := 428.0
	_old(sheet, "prop", 2, Vector2(38, y2_old))
	_new_piece(sheet, "caixa", Vector2(38, y2_new))
	_old(sheet, "barrel", 0, Vector2(112, y2_old))
	_new_piece(sheet, "barril", Vector2(112, y2_new))
	_old_interactable(sheet, "quest_object", "amostra", Vector2(186, y2_old))
	_new_piece(sheet, "anfora", Vector2(186, y2_new))
	_old_interactable(sheet, "bell", "bell_sun", Vector2(262, y2_old))
	_new_piece(sheet, "sino_sol", Vector2(244, y2_new))
	_new_piece(sheet, "sino_sol_balanco", Vector2(282, y2_new))
	_old_interactable(sheet, "lever", "amostra_lever", Vector2(345, y2_old))
	_new_piece(sheet, "alavanca_cima", Vector2(332, y2_new))
	_new_piece(sheet, "alavanca_baixo", Vector2(358, y2_new))
	_old_interactable(sheet, "dial", "amostra_dial", Vector2(420, y2_old))
	_new_piece(sheet, "obelisco_giro_0", Vector2(408, y2_new))
	_new_piece(sheet, "obelisco_giro_1", Vector2(434, y2_new))
	_old(sheet, "dog", 0, Vector2(492, y2_old))
	_new_piece(sheet, "cao_parado", Vector2(488, y2_new))
	_old(sheet, "dog", 3, Vector2(562, y2_old))
	_new_piece(sheet, "cao_andar_1", Vector2(562, y2_new))
	_band(sheet, Vector2(0, y2_new + 2), SIZE.x)
	for item in [["caixa", 38], ["barril", 112], ["ânfora", 186], ["sino", 263], ["alavanca", 345], ["obelisco", 421], ["cão", 490], ["andando", 562]]:
		_label(sheet, item[0], Vector2(float(item[1]) - _tw(item[0]) * .5, y2_new))
	for i in 30:
		await process_frame
	world.player.position = sheet.position + Vector2(-400, 900)
	world.player.velocity = Vector2.ZERO
	for i in 4:
		await process_frame
	print("SENU ", world.player.position - sheet.position, " vis=", world.player.visible)
	var image := root.get_texture().get_image()
	var at: Vector2 = sheet.get_global_transform_with_canvas().origin
	var crop := Rect2i(Vector2i(at.round()), SIZE)
	image = image.get_region(crop)
	image.resize(SIZE.x * ZOOM, SIZE.y * ZOOM, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/objetos_3d"))
	image.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/amostra_estilo.png"))
	print("AMOSTRA ", image.get_size(), " origem=", at, " janela=", root.get_texture().get_size())
	quit()


func _tw(text: String) -> float:
	return Typography.body().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x


func _band(parent: Node2D, at: Vector2, width: int) -> void:
	var band := ColorRect.new()
	band.color = Color(.04, .07, .08, .72)
	band.position = at
	band.size = Vector2(width, 15)
	parent.add_child(band)
