extends SceneTree
## Amostra do método com textura: antigo × novo lado a lado, mesma escala (1:1 do jogo), o mesmo pedaço de
## chão real do Cais em todas as linhas, Senu em pé ao lado e o nome de cada peça. Ampliada 3× (nearest).
## Precisa de janela (sem --headless): godot --path . --script res://tools/objetos_3d/amostra_textura.gd
## Saída: qa/objetos_3d/amostra_textura.png

const V7 := "res://assets/world/port_pixel_v7.png"
const NEW := "res://qa/objetos_3d/pecas_v3/"
const SENU := "res://assets/sprites/senu_3d2d_v1/senu_3d2d_v1"
const UiType = preload("res://scripts/ui/ui_typography.gd")
const W := 400
const ZOOM := 3


func _saida() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--saida="):
			return arg.get_slice("=", 1)
	return "amostra_textura.png"


func _init() -> void:
	_run.call_deferred()


func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


func _load(path: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	img.convert(Image.FORMAT_RGBA8)
	return img


func _sprite(parent: Node, img: Image, pivot: Vector2, at: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = _tex(img)
	s.centered = false
	s.offset = -pivot
	s.position = at
	parent.add_child(s)


func _old(parent: Node, frame: int, at: Vector2) -> void:
	# Célula 192 do atlas v7, pivô (96, 176), como Art.draw_prop.
	var atlas := _load(V7)
	var cell := atlas.get_region(Rect2i((frame % 4) * 192, (frame / 4) * 192, 192, 192))
	_sprite(parent, cell, Vector2(96, 176), at)


func _new(parent: Node, name: String, at: Vector2) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NEW + name + ".json"))
	_sprite(parent, _load(NEW + name + ".png"), Vector2(meta["pivot"][0], meta["pivot"][1]), at)


func _senu(parent: Node, at: Vector2) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SENU + ".json"))
	var r: Array = data["clipes"]["repouso"]["direcoes"]["2"][0]
	var img := _load(SENU + ".png").get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	_sprite(parent, img, -Vector2(float(r[4]), float(r[5])), at)


func _label(parent: Node, text: String, at: Vector2, color := Color("f3d27a")) -> void:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_override("font", UiType.body())
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


func _row(root_node: Node, y: float, h: float, floor: Image, title: String, old_frame: int, news: Array, old_x: float, new_x: Array, base: float) -> void:
	var band := Node2D.new()
	band.position = Vector2(0, y)
	root_node.add_child(band)
	var bg := TextureRect.new()
	bg.texture = _tex(floor.get_region(Rect2i(0, 0, W, int(h))))
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	band.add_child(bg)
	_old(band, old_frame, Vector2(old_x, base))
	for i in news.size():
		_new(band, news[i], Vector2(new_x[i], base))
	_senu(band, Vector2(W - 22, base))
	var strip := ColorRect.new()
	strip.color = Color(.04, .07, .08, .8)
	strip.position = Vector2(0, h - 14)
	strip.size = Vector2(W, 14)
	band.add_child(strip)
	_label(band, "antigo", Vector2(W / 4 - 22, h - 18), Color("bdad89"))
	_label(band, "novo (textura)", Vector2(W * 3 / 4 - 60, h - 18))
	_label(band, "Senu", Vector2(W - 40, h - 18), Color("bdad89"))
	var tstrip := ColorRect.new()
	tstrip.color = Color(.04, .07, .08, .8)
	tstrip.size = Vector2(W, 14)
	band.add_child(tstrip)
	band.move_child(tstrip, 1)
	_label(band, title, Vector2(4, -2), Color("eee0ba"))


func _run() -> void:
	# Chão: trecho real do Cais sem peças (captura de amostra_estilo.gd -- --qa --so-chao --onde=22,4).
	# O MESMO recorte de 200 px sob o antigo e sob o novo.
	var half := _load("res://qa/objetos_3d/chao.png").get_region(Rect2i(330, 0, W / 2, 150))
	var floor := Image.create(W, 150, false, Image.FORMAT_RGBA8)
	floor.blit_rect(half, Rect2i(0, 0, W / 2, 150), Vector2i.ZERO)
	floor.blit_rect(half, Rect2i(0, 0, W / 2, 150), Vector2i(W / 2, 0))
	var vp := SubViewport.new()
	vp.size = Vector2i(W, 3 * 150)
	vp.transparent_bg = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sheet := Node2D.new()
	vp.add_child(sheet)
	_row(sheet, 0, 150, floor, "navio mercante", 42, ["navio"], 100, [270], 130)
	_row(sheet, 150, 150, floor, "casa / armazém", 40, ["casa"], 100, [270], 130)
	_row(sheet, 300, 150, floor, "carga: caixa e barril", 37, ["caixa", "barril"], 100, [255, 300], 112)
	for i in 6:
		await process_frame
	var img := vp.get_texture().get_image()
	img.resize(img.get_width() * ZOOM, img.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/" + _saida()))
	print("AMOSTRA_TEXTURA ", img.get_size())
	quit()
