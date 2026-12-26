extends RefCounted

## Ren e a Galeria dos Nomes Apagados (fase 5, entrega 3, 16/12/2026; plano aprovado por Kauã
## em tmp/fase5_arvore/PLANO_FASE5.md). Módulo próprio, como o Claustro e as ilhas: o mapa do
## Porto e o Arquivo (zona do Gustavo) não mudam; só entram peças novas no fundo do Arquivo.
##
## - No fundo do Arquivo dos Nomes Velados, um cartucho apagado devolve a Senu o próprio nome:
##   a alma Ren (soul_abilities.gd, campo opcional `souls` do save).
## - Com G, Senu pronuncia o nome: a parede de nomes raspados ao lado se abre e desce para a
##   Galeria, uma sala montada longe do Porto, como os interiores (house_interior.gd).
## - Na Galeria, três Apagados (erased_enemy.gd) são imunes até ouvirem o Ren; a pedra do nome
##   de Apep conta a história; um nicho velado guarda o Nous secreto do Porto.
## O progresso fica em `collected`/`defeated`, como no resto do porto, e só vai ao disco numa torre.

const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Interior = preload("res://scripts/world/house_interior.gd")
const Houses = preload("res://scripts/world/houses.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const ErasedEnemy = preload("res://scripts/actors/erased_enemy.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const SCRIPT_PATH := "res://scripts/world/names_gallery.gd"

const ACTION := "speak_name"
const VOICE_REACH := 80.0
const VOICE_ENEMY_REACH := 130.0
const VOICE_COOLDOWN := .8
const FADE := .22
const NOTE := Color("c9bde8")
const GOLD := Color("dcc28c")
const VIOLET := Color("8a7fb8")
const STONE_XP := 30
const ID_REN := "ren_cartucho"
const ID_WALL := "galeria_parede"
const ID_STONE := "galeria_pedra_apep"
const ID_NICHE := "galeria_nicho"
const ID_NOUS := "nous_galeria"

## No fundo do Arquivo (tiles do Porto): o cartucho e a parede velada, entre as estantes.
const ARCHIVE := {
	"cartouche": Vector2(1.6, -35.0),
	"descent": Vector2(12.0, -35.0),
	"outside": Vector2(12.0, -34.2),
}

## A Galeria, no formato de um interior (house_catalog.gd), fora do catálogo das casas.
const GALLERY := {
	"name": "Galeria dos Nomes Apagados",
	"district": "archive",
	"origin": Vector2i(560, -12),
	"size": Vector2i(12, 8),
	"theme": "crypt",
	"color": Color("4a4756"),
	"wall": Color("56515f"),
	"exit": Vector2(565, -5),
	"spawn": Vector2(565, -5.8),
	"furniture": [
		["naos", Vector2(565.6, -12.15)],
		["lamp_stand", Vector2(564.2, -11.95)],
		["lamp_stand", Vector2(567.0, -11.95)],
		["sealed_jars", Vector2(560.4, -11.5)],
		["scribe_desk", Vector2(570.6, -11.3)],
		["incense", Vector2(569.2, -12.0)],
		["amphora", Vector2(571.1, -7.2)],
		["water_jar", Vector2(560.2, -6.4)]
	],
	"panels": false,
	"frieze": "kheker",
	"wall_decor": [
		["thoth_relief_l", "x0", -10.2],
		["seal_tags_l", "x0", -8.6],
		["weighing_scene_r", "y0", 562.2],
		["djed_relief_r", "y0", 569.4]
	],
	"floor_marks": [
		["ash", Vector2(565.6, -10.2), .7],
		["cracks", Vector2(562.0, -7.6), .8],
		["cracks", Vector2(569.4, -8.8), .6],
		["sand", Vector2(565.0, -5.4), .6]
	],
	"lights": [["glow", Vector2(564.2, -11.95), 1.2], ["glow", Vector2(567.0, -11.95), 1.2]],
}

## Peças de dentro: a pedra do nome, o nicho velado na parede da esquerda e a escada de volta.
const INSIDE := {
	"stone": Vector2(565.6, -10.6),
	"niche": Vector2(560.35, -9.2),
	"exit": Vector2(565, -5.2),
}

const ENEMIES := [
	["apagado_01", Vector2(562.6, -9.0)],
	["apagado_02", Vector2(568.8, -9.4)],
	["apagado_03", Vector2(566.0, -7.6)],
]

const TEXTS := {
	"cartouche": ["O cartucho apagado", "Sobre a mesa de um escriba, no fundo do Arquivo, um cartucho de madeira com o nome raspado a faca. Só ficou o contorno oval, o laço de corda que protege um nome.\n\nSenu passa o dedo pelos sulcos e a mão sabe o caminho antes da cabeça: os traços são os do próprio nome dele. Alguém o raspou daqui. Ninguém o tirou de dentro dele.\n\nSenu diz o nome em voz baixa, e o Arquivo inteiro parece ouvir."],
	"wall_closed": ["A parede dos nomes raspados", "Uma parede inteira de cartuchos raspados. Entre eles corre um vento frio, de baixo, como de uma escada.\n\nNenhum nome responde a quem não tem o próprio."],
	"wall_ren": ["A parede dos nomes raspados", "Uma parede inteira de cartuchos raspados. Entre eles corre um vento frio, de baixo.\n\nPronuncie o nome diante dela (G)."],
	"stone": ["A pedra do nome de Apep", "Uma pedra negra, mais velha que o Arquivo. Os sacerdotes escreviam nela o nome de Apep para depois raspá-lo: quem apaga o nome da serpente a impede de existir.\n\nMas o nome foi escrito e raspado tantas vezes que a pedra guardou o sulco. A sombra que a serpente deixou no Porto tem a forma desse sulco.\n\nOs Apagados que vagam aqui são os outros nomes raspados junto com o dela."],
	"niche_closed": ["Um nicho selado", "Um nicho fechado por um cartucho sem nome. Algo brilha atrás da pedra.\n\nPronuncie o nome diante dele (G)."],
	"niche_locked": ["Um nicho selado", "Um nicho fechado por um cartucho sem nome. Algo brilha atrás da pedra."],
}


## Peça interativa: cartucho, parede velada, pedra, nicho ou escada.
class GalleryFixture extends PortInteractable:
	var piece := ""
	var handler: Script
	var destination := Vector2.ZERO

	func _ready() -> void:
		kind = "isle_altar"
		super._ready()

	func extra_activate(game) -> bool:
		return handler != null and handler.activate(game, self)

	func footprint() -> PackedVector2Array:
		match piece:
			"cartouche":
				return PackedVector2Array([Vector2(-15, -5), Vector2(0, -12), Vector2(15, -5), Vector2(0, 2)])
			"stone":
				return PackedVector2Array([Vector2(-9, -3), Vector2(0, -7), Vector2(9, -3), Vector2(0, 1)])
		return PackedVector2Array()

	## A parede dos nomes raspados em 3D+2D (ped_parede_nomes); sem a peça, o kit_estela antigo.
	## Devolve o ponto do primeiro sulco violeta.
	func _estela_nomes(offset: Vector2) -> Vector2:
		var art: Dictionary = Bairros3D.entry("ped_parede_nomes") if Bairros3D.on() else {}
		draw_set_transform(offset)
		if art.is_empty():
			if not Art.draw_prop(self, "kit_estela"):
				draw_rect(Rect2(-12, -60, 24, 58), Color("5a5f5a"))
			draw_set_transform(Vector2.ZERO)
			return offset + Vector2(0, -50)
		draw_texture(art["texture"], -Vector2(art["pivot"]))
		draw_set_transform(Vector2.ZERO)
		return offset + _anchor(art, "sulcos", Vector2(0, -50))

	func _draw() -> void:
		if highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 21, 0, TAU, 24, GOLD, 1)
			draw_set_transform(Vector2.ZERO)
		var glow := .55 + .25 * sin(time * 2.4)
		match piece:
			"cartouche":
				# A mesa do escriba (kit 3D+2D do Porto) com o cartucho raspado deitado por cima.
				if not Art.draw_prop(self, "kit_mesa_escriba"):
					draw_rect(Rect2(-16, -22, 32, 20), Color("6b5236"))
				var plate := PackedVector2Array([Vector2(-7, -31), Vector2(0, -35), Vector2(7, -31), Vector2(0, -27)])
				draw_colored_polygon(plate, Color("8a6c48"))
				draw_polyline(PackedVector2Array([plate[0], plate[1], plate[2], plate[3], plate[0]]), Color("4a3826"), 1.0)
				draw_line(Vector2(-3, -31), Vector2(3, -31), Color("5e4a32"), 1)
				if not opened:
					draw_rect(Rect2(-1, -40, 2, 2), Color(GOLD, glow))
			"descent":
				if opened:
					# A estela recuou: a boca de uma escada estreita desce para o escuro.
					draw_colored_polygon(PackedVector2Array([Vector2(-16, -2), Vector2(0, -10), Vector2(16, -2), Vector2(0, 6)]), Color("0b0f12"))
					for step in range(3):
						var inset := 3.0 + step * 3.5
						draw_polyline(PackedVector2Array([Vector2(-16 + inset, -2), Vector2(0, -10 + inset * .5), Vector2(16 - inset, -2)]), Color("3b3f42"), 1.0)
					draw_colored_polygon(PackedVector2Array([Vector2(-10, -2), Vector2(0, -7), Vector2(10, -2), Vector2(0, 3)]), Color(VIOLET, .22 * glow))
					_estela_nomes(Vector2(18, -6))
				else:
					# A estela dos nomes raspados (kit 3D+2D do Porto) com os sulcos violeta.
					var top := _estela_nomes(Vector2.ZERO)
					for row in range(4):
						draw_line(top + Vector2(-6, row * 8), top + Vector2(5, row * 8 + 1), Color(VIOLET, .35 + .25 * glow), 1)
			"stone":
				draw_colored_polygon(PackedVector2Array([Vector2(-9, -2), Vector2(0, -6), Vector2(9, -2), Vector2(0, 2)]), Color(.02, .02, .03, .35))
				var apep: Dictionary = Bairros3D.entry("ped_pedra_apep") if Bairros3D.on() else {}
				if not apep.is_empty():
					# Basalto 3D+2D (bairros.py ped_pedra_apep); o S violeta continua aqui, na âncora "sulco".
					draw_texture(apep["texture"], -Vector2(apep["pivot"]))
					var at := _anchor(apep, "sulco", Vector2(0, -16)) - Vector2(0, -16)
					draw_polyline(PackedVector2Array([at + Vector2(-3, -24), at + Vector2(2, -21), at + Vector2(-2, -16), at + Vector2(3, -12), at + Vector2(-1, -7)]), Color(VIOLET, glow), 1.0)
					return
				draw_colored_polygon(PackedVector2Array([Vector2(-8, -3), Vector2(-7, -27), Vector2(0, -31), Vector2(7, -27), Vector2(8, -3), Vector2(0, 0)]), Color("1d1b24"))
				draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(8, -3), Vector2(7, -27), Vector2(0, -31)]), Color("15131b"))
				# O sulco da serpente: um S raspado que brilha violeta.
				var curve := PackedVector2Array([Vector2(-3, -24), Vector2(2, -21), Vector2(-2, -16), Vector2(3, -12), Vector2(-1, -7)])
				draw_polyline(curve, Color(VIOLET, glow), 1.0)
			"niche":
				var nicho: Dictionary = Bairros3D.entry("ped_nicho_aberto" if opened else "ped_nicho") if Bairros3D.on() else {}
				if not nicho.is_empty():
					# Moldura 3D+2D (bairros.py ped_nicho); o selo violeta e o brilho do Nous seguem aqui, nas âncoras.
					draw_texture(nicho["texture"], -Vector2(nicho["pivot"]))
					if opened:
						if active:
							var orb := _anchor(nicho, "brilho", Vector2(4, -22)) + Vector2(0, roundf(sin(time * 2.0)))
							draw_circle(orb, 2.5, Color(GOLD, glow))
							draw_circle(orb, 4.5, Color(GOLD, .2 * glow))
					else:
						var seal := _anchor(nicho, "selo", Vector2(3, -27))
						draw_arc(seal + Vector2(0, 2), 3.5, 0, TAU, 12, Color("6e6878"), 1.0)
						draw_rect(Rect2(seal + Vector2(-1, -2), Vector2(1, 1)), Color(VIOLET, glow))
					return
				draw_colored_polygon(PackedVector2Array([Vector2(-2, -36), Vector2(9, -30), Vector2(9, -14), Vector2(-2, -20)]), Color("2a2730") if opened else Color("4b4752"))
				if opened:
					if active:
						var bob := roundf(sin(time * 2.0))
						draw_circle(Vector2(4, -22 + bob), 2.5, Color(GOLD, glow))
						draw_circle(Vector2(4, -22 + bob), 4.5, Color(GOLD, .2 * glow))
				else:
					draw_arc(Vector2(3.5, -25), 3.5, 0, TAU, 12, Color("6e6878"), 1.0)
					draw_rect(Rect2(3, -29, 1, 1), Color(VIOLET, glow))
			"exit":
				draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(0, 6), Vector2(12, 0), Vector2(0, -6)]), Color(.55, .5, .38, .55))
				if highlighted:
					draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(0, 4), Vector2(8, 0), Vector2(0, -4)]), Color(.96, .85, .58, .35 + sin(time * 4.0) * .1))


## Ouve a tecla G (só depois do Ren) e um anel de voz que se abre em volta de Senu.
class RenVoice extends Node:
	var game: Node
	var handler: Script
	var cooldown := 0.0

	func _physics_process(delta: float) -> void:
		cooldown = maxf(0.0, cooldown - delta)
		if cooldown <= 0.0 and InputMap.has_action(ACTION) and Input.is_action_just_pressed(ACTION):
			if handler.speak(game):
				cooldown = VOICE_COOLDOWN


class VoiceRing extends Node2D:
	var life := .6

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var t := 1.0 - life / .6
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
		draw_arc(Vector2.ZERO, 10.0 + t * VOICE_REACH, 0, TAU, 40, Color(GOLD, (1.0 - t) * .8), 1.0)
		draw_arc(Vector2.ZERO, 6.0 + t * VOICE_REACH * .7, 0, TAU, 32, Color(VIOLET, (1.0 - t) * .5), 1.0)


# ---------------------------------------------------------------- montagem

static func build(game) -> void:
	_ensure_action()
	var handler: Script = load(SCRIPT_PATH)
	var room := Interior.new()
	room.house_id = "galeria_nomes"
	room.house = GALLERY
	game.world_stage.add_child(room)
	for piece in GALLERY["furniture"]:
		var furniture := Interior.Furniture.new()
		furniture.kind = piece[0]
		furniture.position = Layout.iso(piece[1])
		furniture.fit_to_floor(GALLERY)
		furniture.remember_base()
		furniture.house_id = "galeria_nomes"
		game.actors.add_child(furniture)
	_fixture(game, handler, ID_REN, "cartouche", ARCHIVE["cartouche"])
	_fixture(game, handler, ID_WALL, "descent", ARCHIVE["descent"]).destination = Vector2(GALLERY["spawn"])
	_fixture(game, handler, ID_STONE, "stone", INSIDE["stone"])
	_fixture(game, handler, ID_NICHE, "niche", INSIDE["niche"])
	_fixture(game, handler, "galeria_saida", "exit", INSIDE["exit"]).destination = ARCHIVE["outside"]
	for spawn in ENEMIES:
		_spawn_erased(game, spawn[0], spawn[1])
	var voice := RenVoice.new()
	voice.name = "RenVoice"
	voice.game = game
	voice.handler = handler
	game.add_child(voice)
	refresh(game)

static func _ensure_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	InputMap.action_add_event(ACTION, key)

static func _fixture(game, handler: Script, id: String, piece: String, tile: Vector2) -> GalleryFixture:
	var item := GalleryFixture.new()
	item.item_id = id
	item.piece = piece
	item.handler = handler
	item.position = Layout.iso(tile)
	game.actors.add_child(item)
	return item

static func _spawn_erased(game, id: String, tile: Vector2) -> void:
	if id in game.store.data["defeated"]:
		return
	var enemy: VeilEnemy = ErasedEnemy.new()
	enemy.enemy_id = id
	enemy.archetype = "keeper"
	enemy.target = game.player
	enemy.position = Layout.iso(tile)
	enemy.defeated.connect(Callable(game, "_drop_loot").bind(enemy))
	enemy.defeated.connect(Callable(game, "_on_enemy_defeated"))
	game.actors.add_child(enemy)

## Estado de cada peça pelo save: aberto, ativo e o texto da interação.
static func refresh(game) -> void:
	var data: Dictionary = game.store.data
	var ren := Souls.has(data, "ren")
	for item in game.get_tree().get_nodes_in_group("interactables"):
		if not item is GalleryFixture:
			continue
		match item.piece:
			"cartouche":
				item.opened = ren
				item.label = "Reler o cartucho apagado" if ren else "Examinar o cartucho apagado"
			"descent":
				item.opened = _has(game, ID_WALL)
				item.label = "Descer à Galeria dos Nomes Apagados" if item.opened else "Examinar a parede dos nomes raspados"
			"stone":
				item.label = "Ler a pedra do nome de Apep"
			"niche":
				item.opened = _has(game, ID_NICHE)
				item.active = not _has(game, ID_NOUS)
				item.label = "Pegar o Nous escondido" if item.opened else "Examinar o nicho selado"
			"exit":
				item.label = "Subir ao Arquivo dos Nomes Velados"
		item.queue_redraw()

## Senu está na Galeria (a sala fica além da linha dos interiores, longe das casas).
static func inside(game) -> bool:
	if game.player == null:
		return false
	var tile := Layout.unproject(game.player.position)
	var origin := Vector2(GALLERY["origin"])
	return Rect2(origin - Vector2.ONE, Vector2(GALLERY["size"]) + Vector2.ONE * 2).has_point(tile)

# ---------------------------------------------------------------- interação

static func activate(game, item) -> bool:
	var data: Dictionary = game.store.data
	match item.piece:
		"cartouche":
			var first := Souls.grant(data, "ren")
			if first:
				game.store.collect(ID_REN, 0)
				game.call("_save")
				refresh(game)
				_sound(item, "chest_open")
				game.hud.show_dialog(TEXTS["cartouche"][0], TEXTS["cartouche"][1] + "\n\n◆ Alma recuperada: Ren, o Nome. Aperte G para pronunciar o nome diante de paredes e de quem o perdeu. Na Árvore, as folhas de Apep deixam de estar veladas.")
				game.hud.toast("Alma · Ren, o Nome · G pronuncia o nome", NOTE, 6)
			else:
				game.hud.show_dialog(TEXTS["cartouche"][0], TEXTS["cartouche"][1])
			return true
		"descent":
			if item.opened:
				return travel(game, item.destination, true)
			var text: Array = TEXTS["wall_ren"] if Souls.has(data, "ren") else TEXTS["wall_closed"]
			game.hud.show_dialog(text[0], text[1])
			return true
		"stone":
			var first: bool = game.store.collect(ID_STONE, 0)
			game.hud.show_dialog(TEXTS["stone"][0], TEXTS["stone"][1])
			if first:
				game.collect_loot("xp", STONE_XP)
				game.call("_save")
			return true
		"niche":
			if not item.opened:
				var text: Array = TEXTS["niche_closed"] if Souls.has(data, "ren") else TEXTS["niche_locked"]
				game.hud.show_dialog(text[0], text[1])
				return true
			if not game.store.collect(ID_NOUS, 1):
				return false
			item.active = false
			_sound(item, "chest_open")
			game.call("_save")
			game.hud.toast("Nous secreto do Porto · +1 Fragmento de Nous", GOLD, 4)
			refresh(game)
			return true
		"exit":
			return travel(game, item.destination, false)
	return false

## G: o nome abre paredes e nichos velados por perto e quebra o escudo dos Apagados.
static func speak(game) -> bool:
	if game.player == null or game.player.dead or not game.player.controls_enabled or game.get_tree().paused:
		return false
	if not Souls.has(game.store.data, "ren"):
		return false
	var player: Node2D = game.player
	var ring := VoiceRing.new()
	ring.position = player.position
	ring.z_index = 2
	game.actors.add_child(ring)
	var heard := 0
	for item in game.get_tree().get_nodes_in_group("interactables"):
		if not item is GalleryFixture or item.piece not in ["descent", "niche"] or item.opened:
			continue
		if player.position.distance_to(item.position) <= VOICE_REACH:
			game.store.collect(item.item_id, 0)
			heard += 1
			_sound(item, "door_open")
	for enemy in game.get_tree().get_nodes_in_group("erased_enemies"):
		if is_instance_valid(enemy) and player.position.distance_to(enemy.position) <= VOICE_ENEMY_REACH and enemy.hear_name():
			heard += 1
	# Lajes veladas de outros mapas (catacombs.gd) ouvem o mesmo nome.
	for slab in game.get_tree().get_nodes_in_group("veiled_walls"):
		if player.position.distance_to(slab.position) <= VOICE_REACH and slab.hear_name(game):
			heard += 1
	if heard > 0:
		game.call("_save")
		refresh(game)
	player.emit_signal("combat_feedback", "REN" if heard > 0 else "REN · ninguém responde", GOLD if heard > 0 else NOTE)
	return true

## Desce à Galeria ou sobe ao Arquivo, com o mesmo escurecer das portas das casas.
static func travel(game, to: Vector2, entering: bool) -> bool:
	if game.house_busy or game.respawning:
		return false
	game.house_busy = true
	game.player.controls_enabled = false
	game.player.velocity = Vector2.ZERO
	_sound(game.player, "door_open")
	var fade: ColorRect = Houses._fade(game)
	var tween: Tween = game.create_tween()
	tween.tween_property(fade, "color:a", 1.0, FADE)
	tween.tween_callback(func(): arrive(game, to, entering))
	tween.tween_property(fade, "color:a", 0.0, FADE)
	tween.tween_callback(func():
		game.house_busy = false
		if not game.opening_active:
			game.player.controls_enabled = true)
	return true

static func arrive(game, to: Vector2, entering: bool) -> void:
	game.player.velocity = Vector2.ZERO
	game.player.position = Layout.iso(to)
	var camera: Camera2D = game.player.get_node_or_null("IsometricCamera")
	if camera != null:
		camera.reset_smoothing()
	game.current_room = "archive"
	if entering and not game.has_meta("names_gallery_seen"):
		game.set_meta("names_gallery_seen", true)
		game.hud.toast("Galeria dos Nomes Apagados · os Apagados só se ferem depois de ouvir o Ren (G)", NOTE, 6)

static func _has(game, id: String) -> bool:
	return id in game.store.data["collected"]

static func _sound(at: Node2D, bank: String) -> void:
	if Sfx.has_bank(bank):
		Sfx.play(at, bank, at.global_position)
