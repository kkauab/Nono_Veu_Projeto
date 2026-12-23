extends SceneTree
## Prévia de um bairro com as peças 3D novas (tools/blender/objetos_3d/bairros.py), SEM ligar nada no jogo:
## no mundo montado em --qa, captura o recorte como está hoje; depois esconde as peças de cena trocadas,
## põe a arte nova no mesmo pivô (mesma ordem de profundidade, dentro de actors) e captura de novo.
## Hoje em cima, novo embaixo, 2x, Senu em pé.
## Uso: godot --path . --script res://tools/objetos_3d/bairro_previa.gd -- --qa --so=market [--saida=nome]
const MainScene = preload("res://scenes/boot/main.tscn")
const Layout = preload("res://scripts/world/port_layout.gd")
const DIR := "res://qa/objetos_3d/bairros_v1/"
const VIEW := Vector2i(800, 460)
const ZOOM := 2
## Por bairro: centro do recorte (tile), tamanho do recorte (px do jogo), lugar do Senu (tile), troca por tipo
## (ou "tipo@x;y" para uma peça só; a específica ganha da geral) e peças novas sem antecessora.
const BAIRROS := {
	"market": {"centro": Vector2(22.6, -3.2), "vista": Vector2i(1000, 600), "senu": Vector2(22.6, 0.6), "titulo": "Mercado das Cinzas",
		"troca": {"warehouse": ["merc_casa", "merc_casa_b"], "crate@15;-1": "res://qa/objetos_3d/pecas_v3/caixa",
			"barrel@15;-1": "res://qa/objetos_3d/pecas_v3/barril", "kit_anforas": "merc_jarros_chao", "kit_sacos": "merc_sacos", "warehouse@20;-3.5": "merc_deposito", "warehouse@25;-3.5": "merc_pesagem",
			"stall@18;-1": "merc_banca_peixe", "stall@24;3.5": "merc_banca_tamaras", "crate": "merc_balanca", "barrel": "merc_jarros",
			"kit_cestos": "merc_cestos", "torch": "merc_tocha", "pillar": "merc_tecidos", "arch": "merc_portal"},
		"novas": [["merc_mastro", Vector2(23.4, -6.0)], ["merc_tapete", Vector2(16.6, -2.0)], ["merc_sacos", Vector2(22.3, -4.0)],
			["merc_jarros_chao", Vector2(26.6, -1.4)], ["merc_tapete", Vector2(17.6, 2.6)], ["merc_sacos", Vector2(20.6, 3.6)],
			["merc_jarros_chao", Vector2(18.4, -4.3)]]},
	"kilns": {"centro": Vector2(64.6, 2.2), "vista": Vector2i(1240, 760), "senu": Vector2(63.2, 1.6), "titulo": "Fornos do Bronze Esquecido",
		"troca": {"warehouse@73.2;-6.1": "forn_casa", "warehouse@65;-2.8": "forn_forja", "kit_forno@68;1.1": "forn_grande", "kit_forno@59.4;-2.6": "forn_menor",
			"kit_forno@61.4;-3.1": "forn_menor_b", "kit_bigorna": "forn_bigorna", "kit_anforas": "forn_agua", "kit_lenha": "forn_lenha",
			"wall": "forn_muro", "torch": "forn_braseiro", "pillar": "forn_torre", "crate": "forn_caixa", "rubble": "forn_escoria",
			"barrel": "forn_tina"},
		"novas": []},
}
## Brasa no chão em frente às bocas (px do jogo a partir do pivô da peça, raio) e fumaça nas chaminés.
const GLOW := {"forn_grande": [[Vector2(0, -3), 34.0]], "forn_menor": [[Vector2(0, -5), 26.0]], "forn_forja": [[Vector2(-44, -8), 40.0]],
	"forn_braseiro": [[Vector2(0, -10), 18.0]]}
const SMOKE := {"forn_grande": [Vector2(0, -127)], "forn_forja": [Vector2(3, -239)], "forn_menor_b": [Vector2(0, -85)],
	"forn_torre": [Vector2(0, -85)], "forn_casa": [Vector2(0, -173)]}

var world: Node2D
var sub: SubViewport
var label: Label


## Arte nova no pivô da peça antiga (o canto da frente da base), espelhada como ela.
class Piece extends Node2D:
	var texture: Texture2D
	var pivot := Vector2.ZERO
	var mirror := false

	func _draw() -> void:
		if mirror:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		draw_texture(texture, -pivot)


## Brilho de brasa no chão: elipses 2:1 somadas (aditivo), mais forte no meio.
class Glow extends Node2D:
	var radius := 30.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.5))
		for k in 6:
			var r := radius * (1.0 - k / 6.0)
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.45, 0.12, 0.07 + 0.02 * k))


## Fumaça leve: baforadas cinzentas subindo e abrindo com o vento (t anima; 0 na imagem parada).
class Smoke extends Node2D:
	var t := 0.0

	func _draw() -> void:
		for k in 9:
			var f := fposmod(k / 9.0 + t, 1.0)
			var p := Vector2(18.0 * f + 5.0 * sin(f * 6.0 + k), -90.0 * f)
			var r := 5.0 + 15.0 * f
			draw_circle(p, r, Color(0.36, 0.34, 0.33, 0.6 * (1.0 - f)))
			draw_circle(p + Vector2(-r * .3, -r * .3), r * .55, Color(0.55, 0.52, 0.5, 0.35 * (1.0 - f)))


func _init() -> void:
	_run.call_deferred()


var view := VIEW

func _shot(center: Vector2, text: String) -> Image:
	label.text = text
	for i in 8:
		sub.canvas_transform = Transform2D(0, Vector2(ZOOM, ZOOM), 0, Vector2(view * ZOOM) * .5 - center.round() * ZOOM)
		await process_frame
	await RenderingServer.frame_post_draw
	return sub.get_texture().get_image()


var smokes: Array = []
var totems: Array = []

func _props(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is PortProp:
			out.append(child)
		elif child is PortInteractable and child.kind == "shrine":
			totems.append(child)
		_props(child, out)


func _extras(piece: Node2D, name: String) -> void:
	for g in GLOW.get(name, []):
		var glow := Glow.new()
		glow.radius = g[1]
		glow.position = g[0] * (Vector2(-1, 1) if piece.mirror else Vector2.ONE)
		piece.add_child(glow)
	for at in SMOKE.get(name, []):
		var smoke := Smoke.new()
		smoke.position = at
		smoke.z_index = 50
		smoke.t = randf()
		piece.add_child(smoke)
		smokes.append(smoke)


func _art(name: String) -> Array:
	var base := DIR if not name.begins_with("res://") else ""
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + name + ".json"))
	var texture := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(base + name + ".png")))
	return [texture, Vector2(meta["pivot"][0], meta["pivot"][1])]


func _run() -> void:
	var only := "market"
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--so="): only = arg.trim_prefix("--so=")
		if arg.begins_with("--saida="): out = arg.trim_prefix("--saida=")
	if out == "":
		out = {"market": "bairro_mercado_r2", "kilns": "bairro_fornos_r2"}.get(only, "bairro_%s_r2" % only)
	var plan: Dictionary = BAIRROS[only]
	view = plan.get("vista", VIEW)
	var room: Dictionary = {}
	for r in Layout.ROOMS:
		if r["id"] == only: room = r
	world = MainScene.instantiate()
	root.add_child(world)
	for i in 3: await process_frame
	world.hud.show_overlay("")
	world.hud.visible = false
	world.player.controls_enabled = false
	for enemy in get_nodes_in_group("enemies"): enemy.queue_free()
	world.player.global_position = Layout.iso(plan["senu"])
	sub = SubViewport.new()
	sub.size = view * ZOOM
	sub.world_2d = world.world_view.world_2d
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(sub)
	var layer := CanvasLayer.new()
	sub.add_child(layer)
	var band := ColorRect.new()
	band.color = Color(0.06, 0.09, 0.1, 0.82)
	band.size = Vector2(view.x * ZOOM, 34)
	layer.add_child(band)
	label = Label.new()
	label.position = Vector2(12, 4)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color("f2dfb0"))
	layer.add_child(label)
	var center := Layout.iso(plan["centro"])
	var before := await _shot(center, "%s — hoje" % plan["titulo"])
	var area := Rect2(room["rect"]).grow(5.0)
	var swapped := 0
	var troca: Dictionary = plan["troca"]
	var nodes: Array = []
	_props(world, nodes)
	for node in nodes:
		var tile := Layout.unproject(node.global_position)
		if not area.has_point(tile):
			continue
		var key := "%s@%s;%s" % [node.kind, str(snappedf(tile.x, .1)), str(snappedf(tile.y, .1))]
		var name := ""
		for k in troca:
			if k == node.kind or (k.contains("@") and k.get_slice("@", 0) == node.kind and Vector2(float(k.get_slice("@", 1).get_slice(";", 0)), float(k.get_slice(";", 1))).distance_to(tile) < .15):
				var pick: Variant = troca[k]
				# Lista: variantes alternadas pela posição (casas iguais não ficam lado a lado).
				name = pick[int(abs(round(tile.x * 3.0 + tile.y * 7.0))) % pick.size()] if pick is Array else pick
				if k.contains("@"): break
		if name == "":
			print("FICA ", key)
			continue
		var art := _art(name)
		var piece := Piece.new()
		piece.texture = art[0]
		piece.pivot = art[1]
		piece.mirror = node.mirror
		piece.position = node.position
		node.visible = false
		node.get_parent().add_child(piece)
		_extras(piece, name)
		swapped += 1
		print("TROCA ", key, " -> ", name, " espelho ", node.mirror)
	# Teste do obelisco da torre com a textura nova (só na imagem).
	for totem in totems:
		if not area.has_point(Layout.unproject(totem.global_position)):
			continue
		var tart := _art("totem_v3")
		var tpiece := Piece.new()
		tpiece.texture = tart[0]
		tpiece.pivot = tart[1]
		tpiece.global_position = totem.global_position
		totem.visible = false
		totem.get_parent().add_child(tpiece)
		tpiece.global_position = totem.global_position
		swapped += 1
		print("TROCA torre -> totem_v3 ", Layout.unproject(totem.global_position))
	for item in plan["novas"]:
		var art := _art(item[0])
		var piece := Piece.new()
		piece.texture = art[0]
		piece.pivot = art[1]
		piece.position = Layout.iso(item[1])
		world.actors.add_child(piece)
		_extras(piece, item[0])
		swapped += 1
	var after := await _shot(center, "%s — novo (%d peças 3D; prévia, fora do jogo)" % [plan["titulo"], swapped])
	var w := view.x * ZOOM
	var h := view.y * ZOOM
	var sheet := Image.create(w, h * 2 + 8, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("0e1416"))
	sheet.blit_rect(before, Rect2i(0, 0, w, h), Vector2i(0, 0))
	sheet.blit_rect(after, Rect2i(0, 0, w, h), Vector2i(0, h + 8))
	sheet.save_png(ProjectSettings.globalize_path("res://qa/objetos_3d/%s.png" % out))
	print("BAIRRO_PREVIA ", out, " trocas ", swapped)
	quit()
