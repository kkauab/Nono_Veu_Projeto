extends SceneTree
## Um print por área do mapa (jogo real em --qa, estado do disco, nada salvo): Senu em pé na cena, HUD
## escondido, ampliação 2x inteira (nearest). Cada quadro leva o nome da área e uma linha do que já é
## novo e do que ainda é antigo ali, contado das peças da própria área. Folhas de 4 quadros, 1200 px.
## Uso: godot --path . --script res://tools/objetos_3d/areas_no_jogo.gd -- --qa
## Saída: qa/objetos_3d/areas_r1_1.png, areas_r1_2.png … e qa/objetos_3d/areas_r1.json (a lista).

const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const Objetos3D = preload("res://scripts/world/objetos_3d.gd")
const Arte3D2D = preload("res://scripts/core/arte_3d2d.gd")
const Art = preload("res://scripts/world/port_art.gd")
const Arvores = preload("res://scripts/world/arvores_3d.gd")
const PortoNatural = preload("res://scripts/world/porto_natural.gd")
const VIEW := Vector2i(600, 300)     # px do mundo por quadro
const ZOOM := 2
const PER_SHEET := 4
const ISLES := ["ibis", "wreck"]
const OLD_KINDS := {"house": "casas", "warehouse": "armazéns", "wall": "muros", "arch": "arcos", "crate": "caixas",
	"barrel": "barris", "pillar": "colunas", "statue": "estátuas", "stall": "barracas", "stairs": "escadas",
	"torch": "braseiros", "bell": "sinos", "lever": "alavancas", "dog": "cães"}

var world: Node2D
var sub: SubViewport
var title: Label
var line: Label


func _init() -> void:
	_run.call_deferred()


func _setup() -> void:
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
	band.position = Vector2.ZERO
	band.size = Vector2(VIEW.x * ZOOM, 66)
	layer.add_child(band)
	title = Label.new()
	title.position = Vector2(14, 4)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("f2dfb0"))
	layer.add_child(title)
	line = Label.new()
	line.position = Vector2(14, 38)
	line.add_theme_font_size_override("font_size", 17)
	line.add_theme_color_override("font_color", Color("d6e4dc"))
	layer.add_child(line)


func _shot(center: Vector2) -> Image:
	for i in 10:
		sub.canvas_transform = Transform2D(0, Vector2(ZOOM, ZOOM), 0, Vector2(VIEW * ZOOM) * .5 - center.round() * ZOOM)
		await process_frame
	await RenderingServer.frame_post_draw
	return sub.get_texture().get_image()


func _in(rect: Rect2i, at: Vector2) -> bool:
	var t := Layout.unproject(at)
	return Rect2(rect).grow(.5).has_point(t)


## O que já é novo e o que ainda é antigo nas peças da área (contadas do mundo carregado).
func _summary(district: Dictionary, center_ref: Array) -> Array:
	var rect: Rect2i = district["rect"]
	var new_parts := {}
	var old_parts := {}
	var focus := Vector2.INF
	var focus_size := -1
	for node in world.actors.get_children():
		if not node is Node2D or not _in(rect, node.global_position):
			continue
		var kind := str(node.get("kind")) if node.get("kind") != null else ""
		if node is PortProp:
			if kind == "boat" and Objetos3D.on():
				new_parts["barcos"] = true
			elif kind in ["palm", "tree"]:
				if Arvores.replaces(node):
					new_parts["árvores"] = true
				else:
					old_parts["palmeiras"] = true
			elif Art.has_big(kind):
				new_parts["monumentos" if not kind.begins_with("kit_") else "peças de cena"] = true
				var size: int = 3 if kind.begins_with("grand") or kind == "lighthouse" else 1
				if size > focus_size:
					focus_size = size
					focus = node.global_position
			elif OLD_KINDS.has(kind):
				old_parts[OLD_KINDS[kind]] = true
		elif node.is_in_group("townsfolk"):
			new_parts["moradores"] = true
	if PortoNatural.on():
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				if PortoNatural.covers(Vector2i(x, y)):
					new_parts["chão e cais"] = true
	center_ref.append(focus)
	var news := ["Senu e inimigos"] + new_parts.keys()
	var olds: Array = old_parts.keys()
	if not new_parts.has("chão e cais"):
		olds.push_front("chão")
	return [news, olds]


func _floor_near(target: Vector2) -> Vector2:
	var floor := Objetos3D.floor_tiles()
	var best := target
	var dist := INF
	var t := Layout.unproject(target)
	for dx in range(-8, 9):
		for dy in range(-8, 9):
			var tile := Vector2i((t + Vector2(dx, dy)).round())
			if floor.has(tile):
				var p := Layout.iso(Vector2(tile))
				if p.distance_to(target) < dist:
					dist = p.distance_to(target)
					best = p
	return best


func _run() -> void:
	if not "--qa" in OS.get_cmdline_user_args():
		print("NOTE needs -- --qa")
		quit(1)
		return
	world = MainScene.instantiate()
	root.add_child(world)
	for i in 3:
		await process_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.set_process(false)
	_setup()
	var only := ""
	var out_name := ""
	var senu_tile := Vector2.INF
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--so="): only = arg.trim_prefix("--so=")
		if arg.begins_with("--saida="): out_name = arg.trim_prefix("--saida=")
		if arg.begins_with("--senu="):
			var xy := arg.trim_prefix("--senu=").split(";")
			senu_tile = Vector2(float(xy[0]), float(xy[1]))
	var seen := {}
	var panels: Array = []
	var listing: Array = []
	for district in Layout.ROOMS:
		if only != "" and str(district["id"]) != only:
			continue
		var name := str(district["name"]).replace(" · limiar", "")
		if seen.has(name):
			continue
		seen[name] = true
		var focus_ref: Array = []
		var parts := _summary(district, focus_ref)
		var rect: Rect2i = district["rect"]
		var center := Layout.iso(Vector2(rect.position) + Vector2(rect.size) * .5)
		if focus_ref[0] != Vector2.INF:
			center = focus_ref[0] + Vector2(0, -40)
		var stand := _floor_near(center + Vector2(-70, 30))
		if senu_tile.is_finite():
			stand = Layout.iso(senu_tile)
			center = stand + Vector2(60, -60)
		world.player.global_position = stand
		world.player.velocity = Vector2.ZERO
		var isle_note := "  (ilha sendo refeita pela sessão do mapa: pode estar pela metade)" if str(district["id"]) in ISLES else ""
		if str(district["id"]) == "isle":
			parts[0] = parts[0] + ["chão, margem e plantas (ilha já refeita)"]
			parts[1].erase("chão")
		title.text = name + isle_note
		line.text = "Novo: " + ", ".join(parts[0]) + "   ·   Antigo: " + (", ".join(parts[1]) if not parts[1].is_empty() else "—")
		var img: Image = await _shot(center.lerp(stand, .3))
		panels.append(img)
		listing.append({"area": name, "id": district["id"], "novo": parts[0], "antigo": parts[1], "ilha_em_obra": isle_note != ""})
		print("AREA ", name)
	if out_name != "":
		panels[0].save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/%s.png" % out_name))
		print("AREAS ", out_name, " ", world.player.global_position, " visivel ", world.player.visible)
		quit()
		return
	var sheets := 0
	for start in range(0, panels.size(), PER_SHEET):
		var group := panels.slice(start, start + PER_SHEET)
		var w := VIEW.x * ZOOM
		var h := VIEW.y * ZOOM
		var sheet := Image.create(w, (h + 6) * group.size() - 6, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("0e1416"))
		for i in group.size():
			sheet.blit_rect(group[i], Rect2i(0, 0, w, h), Vector2i(0, i * (h + 6)))
		sheets += 1
		sheet.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/areas_r1_%d.png" % sheets))
	var file := FileAccess.open(ProjectSettings.globalize_path("res://qa/objetos_3d/areas_r1.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(listing, " "))
	print("AREAS folhas ", sheets, " quadros ", panels.size())
	quit()
