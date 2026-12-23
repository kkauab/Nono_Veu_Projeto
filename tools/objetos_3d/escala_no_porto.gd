extends SceneTree
## Escala no Porto (só simulação, nada salvo): o mesmo trecho do mapa real duas vezes, em cima como está
## hoje e embaixo com as peças 3D novas na escala nova (casa 1,5x, navio 2x), nos mesmos pivôs, com o
## Senu em pé. Precisa do Godot com janela e do mundo: -- --qa.
## Uso: godot --path . --script res://tools/objetos_3d/escala_no_porto.gd -- --qa [--onde=x,y] [--senu=x,y] [--saida=nome.png]

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Typography = preload("res://scripts/ui/ui_typography.gd")
const PIECES := "res://qa/objetos_3d/pecas_v3/"
const NEW := {"warehouse": "casa_x15", "boat": "navio_x2", "crate": "caixa", "barrel": "barril"}
const SIZE := Vector2i(1200, 560)
const ZOOM := 1

var world: Node2D
var camera_at := Vector2.ZERO


func _init() -> void:
	_run.call_deferred()


func _props(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is PortProp:
			out.append(child)
		_props(child, out)


func _texture(path: String) -> Texture2D:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img != null else null


func _sprite(prop: PortProp, name: String) -> Sprite2D:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PIECES + name + ".json"))
	var sprite := Sprite2D.new()
	sprite.texture = _texture(PIECES + name + ".png")
	sprite.centered = false
	sprite.offset = -Vector2(meta["pivot"][0], meta["pivot"][1])
	sprite.flip_h = prop.mirror
	if prop.mirror:
		sprite.offset.x = -(sprite.texture.get_width() - float(meta["pivot"][0]))
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.y_sort_enabled = false
	prop.get_parent().add_child(sprite)
	sprite.global_position = prop.global_position
	return sprite


## A janela não passa de 960 px de largura: duas tomadas, câmera à esquerda e à direita, emendadas
## no centro, dão 1200 px do jogo em escala 1:1.
func _wide() -> Image:
	look_at = camera_at
	var shot: Image = await _shot()
	print("ESCALA_PORTO tomada ", shot.get_size())
	return shot


var look_at := Vector2.ZERO


var sub: SubViewport


## Tomada num SubViewport que olha o mesmo mundo 2D, 1:1 e do tamanho pedido, sem depender da janela.
func _shot() -> Image:
	if sub == null:
		sub = SubViewport.new()
		sub.size = SIZE
		sub.world_2d = world.world_view.world_2d
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		root.add_child(sub)
	for i in 12:
		sub.canvas_transform = Transform2D(0, Vector2(SIZE) * .5 - look_at.round())
		world.player.set("gesture", "")
		world.player.velocity = Vector2.ZERO
		world.player.set("_visual_speed", 0.0)
		await process_frame
	await RenderingServer.frame_post_draw
	print("ESCALA_PORTO senu ", world.player.global_position - camera_at)
	return sub.get_texture().get_image()


func _label(img: Image, text: String) -> void:
	pass


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--qa" in args:
		print("NOTE needs -- --qa")
		quit(1)
		return
	var where := Vector2(17.5, 0.6)
	var senu := Vector2(20.5, -1.2)
	var out := "escala_no_porto_r1.png"
	for arg in args:
		if arg.begins_with("--onde="):
			var p := arg.get_slice("=", 1).split(",")
			where = Vector2(float(p[0]), float(p[1]))
		elif arg.begins_with("--senu="):
			var p := arg.get_slice("=", 1).split(",")
			senu = Vector2(float(p[0]), float(p[1]))
		elif arg.begins_with("--saida="):
			out = arg.get_slice("=", 1)
	world = MainScene.instantiate()
	root.add_child(world)
	await process_frame
	await physics_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	var centre := Layout.iso(where)
	world.player.position = Layout.iso(senu)
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	var camera: Camera2D = world.player.get_node("IsometricCamera")
	camera.top_level = true
	camera.global_position = centre
	camera_at = centre
	camera.zoom = Vector2.ONE
	camera.reset_smoothing()
	var before: Image = await _wide()
	var area := Rect2(centre - Vector2(SIZE) * .5 - Vector2(300, 200), Vector2(SIZE) + Vector2(600, 600))
	var props := []
	_props(world, props)
	var swapped := {}
	for prop in props:
		if prop.kind in NEW and area.has_point(prop.global_position):
			var sprite := _sprite(prop, NEW[prop.kind])
			sprite.z_index = prop.z_index
			prop.visible = false
			swapped[prop.kind] = swapped.get(prop.kind, 0) + 1
	var after: Image = await _wide()
	print("ESCALA_PORTO trocadas ", swapped)
	var w := mini(before.get_width(), after.get_width())
	var h := mini(before.get_height(), after.get_height())
	var sheet := Image.create(w, h * 2 + 4, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("14252c"))
	sheet.blit_rect(before, Rect2i(0, 0, w, h), Vector2i(0, 0))
	sheet.blit_rect(after, Rect2i(0, 0, w, h), Vector2i(0, h + 4))
	sheet.resize(w * ZOOM, (h * 2 + 4) * ZOOM, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/" + out))
	print("ESCALA_PORTO ", out, " ", sheet.get_size())
	quit()
