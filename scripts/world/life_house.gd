extends RefCounted

## Casa da Vida (dungeon opcional do Arquivo; docs/CASA_DA_VIDA.md), entrega 1: porta do templo,
## salas, torre e portas. Montagem e interações; os dados vêm de life_house_layout.gd, o chão e
## as paredes de life_house_ground.gd. Usa as peças e a chama das Catacumbas sem mudá-las.
##
## Portas: a condição de cada uma está em Plan.DOORS e é lida do save. Quem a cumpre grava o seu
## id ou flag e chama `sync_doors(game)`; não há outro jeito de abrir.

const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Ground = preload("res://scripts/world/life_house_ground.gd")
const Paint = preload("res://scripts/world/life_house_paint.gd")
const Gate = preload("res://scripts/world/life_house_gate.gd")
const Life = preload("res://scripts/world/life_house_life.gd")
const Puzzles = preload("res://scripts/world/life_house_puzzles.gd")
const Names = preload("res://scripts/world/life_house_names.gd")
const Crypt = preload("res://scripts/world/catacombs_ground.gd")
const Catacombs = preload("res://scripts/world/catacombs.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const Houses = preload("res://scripts/world/houses.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")

const HouseEnemy = preload("res://scripts/actors/life_house_enemy.gd")
const InkSign = preload("res://scripts/actors/ink_sign.gd")
## Tipo em Plan.ENEMY_PLACES → corpo.
const ENEMIES := {"escriba": preload("res://scripts/actors/life_house_scribe.gd"), "vigia": preload("res://scripts/actors/life_house_watcher.gd"),
	"selos": preload("res://scripts/actors/life_house_sealer.gd")}
const GroundSeal = preload("res://scripts/actors/ground_seal.gd")
const Archivist = preload("res://scripts/world/archivist_encounter.gd")

const FADE := .3
## Folga somada à invulnerabilidade na travessia e tirada inteira quando a tela clareia.
const SHELTER := 30.0
const GOLD := Color("dcc28c")
const NOTE := Color("c9bde8")
## Quem está a esta distância da porta do templo quando Senu sai volta ao posto (px do chão).
const CLEAR_REACH := 230.0
const DOOR_HEIGHT := 44.0


## Porta do templo, saída, portas fechadas e pontos de leitura (kind das peças de módulo).
class Fixture extends PortInteractable:
	var piece := ""

	func _ready() -> void:
		kind = "isle_altar"
		if piece == "nicho":
			add_to_group("veiled_walls")
		super._ready()

	func extra_activate(game) -> bool:
		return load("res://scripts/world/life_house.gd").activate(game, self)

	## O Ren (names_gallery.gd) alcançou a parede do Nicho.
	func hear_name(game) -> bool:
		return piece == "nicho" and active and load("res://scripts/world/life_house.gd").speak_niche(game)

	func _draw() -> void:
		if highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 21, 0, TAU, 24, GOLD, 1)
			draw_set_transform(Vector2.ZERO)
		if piece.begins_with("ler_") or piece == "templo":
			draw_rect(Rect2(-1, -22 + roundf(sin(time * 1.8)), 2, 2), Color(GOLD, .5 + .25 * sin(time * 2.4)))


## Folha de porta em fatias de 8 px, cada uma ordenada no seu ponto do batente. Esmaece quando
## Senu está atrás dela. O corpo barra passos, golpes e a sombra do Sheut.
class Door extends StaticBody2D:
	var id := ""
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var opened := false
	## Só na porta do Registro: que encaixes têm placa.
	var sockets := [false, false, false]
	var _target := 1.0
	var _hero: Node2D

	class Slice extends Node2D:
		var door: Door
		var index := 0
		var half := Vector2.ZERO

		func _draw() -> void:
			var cell := Paint.door_cell(door.id)
			var post := cell.size.x > 32 and (index == 0 or index == cell.size.x / 8 - 1)
			if door.opened and not post:
				return
			if door.id == "registro" and Paint.socket_at(index) >= 0 and door.sockets[Paint.socket_at(index)]:
				cell = Paint.filled_cell()
			var up := Vector2(0, -DOOR_HEIGHT)
			var side := half.y < 0.0
			var tone := Color(.80, .78, .84) if side else Color.WHITE
			Ground.RoomChunk.picture(self, -half, half, up, Rect2(cell.position.x + index * 8, cell.position.y, 8, DOOR_HEIGHT), tone)
			# A espessura da folha, vista de cima.
			var depth := Vector2(-6, -3) if side else Vector2(6, -3)
			var spot := Paint.white() / Vector2(Paint.atlas().get_size())
			var cap := (Paint.PALE if post else (Paint.NAVY if door.id == "nicho" else Paint.WOOD)).lightened(.12)
			draw_primitive(PackedVector2Array([-half + up, half + up, half + up + depth, -half + up + depth]), PackedColorArray([cap, cap, cap, cap]), PackedVector2Array([spot, spot, spot, spot]), Paint.atlas())

	func _ready() -> void:
		name = "Porta_" + id
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		y_sort_enabled = true
		collision_layer = 1
		collision_mask = 6
		add_to_group("bairro3d_tick")
		var shape := SegmentShape2D.new()
		shape.a = a
		shape.b = b
		var collider := CollisionShape2D.new()
		collider.name = "Barrier"
		collider.shape = shape
		collider.disabled = opened
		add_child(collider)
		var count := Paint.door_cell(id).size.x / 8
		for index in range(count):
			var slice := Slice.new()
			slice.door = self
			slice.index = index
			slice.half = (b - a) / count * .5
			slice.position = a.lerp(b, (index + .5) / count)
			add_child(slice)

	func set_open(value: bool) -> void:
		opened = value
		get_node("Barrier").set_deferred("disabled", value)
		_redraw()

	func set_sockets(value: Array) -> void:
		if sockets != value:
			sockets = value
			_redraw()

	func _redraw() -> void:
		for child in get_children():
			if child is Slice:
				child.queue_redraw()

	## Chamado dez vezes por segundo pelo relógio dos bairros, só na tela.
	func tick(_delta: float) -> void:
		if not is_instance_valid(_hero):
			_hero = get_tree().get_first_node_in_group("player") as Node2D
		_target = 1.0
		if not opened and is_instance_valid(_hero):
			var at := to_local(_hero.global_position)
			var line := Geometry2D.get_closest_point_to_segment(Vector2(at.x, 0), Vector2(a.x, 0), Vector2(b.x, 0))
			if absf(at.x - line.x) < 14.0:
				var base := lerpf(a.y, b.y, clampf(inverse_lerp(a.x, b.x, at.x), 0.0, 1.0))
				if at.y < base and at.y > base - DOOR_HEIGHT - 4.0:
					_target = .5
		if not is_equal_approx(modulate.a, _target) and not Bairros3D.Ticker.fading.has(self):
			Bairros3D.Ticker.fading.append(self)


## Um tile de mureta ou de estante baixa, ordenado pelo centro. A colisão é a do chão.
class LowWall extends Node2D:
	var room := ""
	var variant := 0
	var faces := [true, true]

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var cell := Rect2(Paint.low_cell(room, variant))
		var up := Vector2(0, -Paint.LOW)
		var left := Vector2(-32, 0)
		var front := Vector2(0, 16)
		var right := Vector2(32, 0)
		if faces[0]:
			Ground.RoomChunk.picture(self, left, front, up, cell, Color.WHITE)
		if faces[1]:
			Ground.RoomChunk.picture(self, front, right, up, cell, Color(.70, .68, .74))
		var spot := Paint.white() / Vector2(Paint.atlas().get_size())
		var uvs := PackedVector2Array([spot, spot, spot, spot])
		var wooden := room == "vida_estantes"
		var top := PackedVector2Array([Vector2(0, -16) + up, right + up, front + up, left + up])
		var tone := Paint.WOOD if wooden else Paint.PALE
		for layer in [[top, tone.lightened(.22)], [_strip(up), tone.lightened(.06)]]:
			draw_primitive(layer[0], PackedColorArray([layer[1], layer[1], layer[1], layer[1]]), uvs, Paint.atlas())
		if wooden:
			_scrolls(up, uvs)

	## Emenda das tábuas e, em metade dos tampos, dois rolos largados.
	func _scrolls(up: Vector2, uvs: PackedVector2Array) -> void:
		var marks := [[Vector2(.47, -.4), Vector2(.03, .8), Paint.WOOD.darkened(.12)]]
		if variant < 2:
			for roll in [[-.30, -.22, .42], [-.18, .08, .36]]:
				marks.append([Vector2(roll[0], roll[1] + .05), Vector2(roll[2], .13), Paint.WOOD.darkened(.45)])
				marks.append([Vector2(roll[0], roll[1]), Vector2(roll[2], .13), Paint.PALE.darkened(.06)])
				marks.append([Vector2(roll[0], roll[1]), Vector2(roll[2], .05), Paint.PALE.lightened(.25)])
				marks.append([Vector2(roll[0] + roll[2] * .45, roll[1]), Vector2(.05, .13), Paint.RED if variant == 0 else Paint.BLUE])
		for mark in marks:
			var from: Vector2 = mark[0]
			var to: Vector2 = from + mark[1]
			var points := PackedVector2Array()
			for corner in [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]:
				points.append(up + Vector2((corner.x - corner.y) * 32, (corner.x + corner.y) * 16))
			draw_primitive(points, PackedColorArray([mark[2], mark[2], mark[2], mark[2]]), uvs, Paint.atlas())

	## O miolo do tampo, recuado só na frente e no fundo: ao longo da fila não há emenda.
	func _strip(up: Vector2) -> PackedVector2Array:
		var x := Vector2(16, 8)
		var y := Vector2(-16, 8) * .78
		return PackedVector2Array([up - x - y, up + x - y, up + x + y, up - x + y])


# ---------------------------------------------------------------- montagem

static func build(game) -> void:
	var ground := Ground.new()
	game.world_stage.add_child(ground)
	game.set_meta("life_house_ground", ground)
	for prop in Plan.PROPS:
		_prop(game, ground, prop)
	for local: Vector2i in Plan.inner_walls():
		var piece := LowWall.new()
		piece.room = Plan.inner_walls()[local]
		piece.variant = posmod(local.x * 7 + local.y * 13, 4)
		piece.faces = [not Plan.is_wall(local + Vector2i(0, 1)), not Plan.is_wall(local + Vector2i(1, 0))]
		piece.position = Layout.iso(Plan.at(Vector2(local)))
		game.actors.add_child(piece)
	var doors := {}
	for entry in Plan.DOORS:
		var door := Door.new()
		var a := Layout.iso(Plan.at(entry["a"]))
		var b := Layout.iso(Plan.at(entry["b"]))
		door.id = entry["id"]
		door.position = (a + b) * .5
		door.a = a - door.position
		door.b = b - door.position
		door.opened = Plan.door_open(entry["id"], game.store.data)
		game.actors.add_child(door)
		doors[entry["id"]] = {"door": door, "item": _fixture(game, entry["id"], Plan.at(entry["front"]), entry["label"])}
	game.set_meta("life_house_doors", doors)
	game.checkpoints[Plan.REST] = Plan.marker("vida_rest_spawn")
	game._add_item(Plan.REST, "shrine", Plan.marker("vida_rest"), "Meditar · salvar e renovar inimigos")
	_fixture(game, "templo", Plan.TEMPLE["door"], "Entrar na Casa da Vida")
	_fixture(game, "saida", Plan.marker("exit"), "Voltar ao Arquivo")
	for id in Plan.READINGS:
		_fixture(game, "ler_" + id, Plan.at(Plan.READINGS[id][0]), Plan.READINGS[id][1])
	Gate.build(game, ground)
	Life.build(game, ground)
	Puzzles.build(game)
	Names.build(game)
	for place in Plan.ENEMY_PLACES:
		_spawn(game, place)
	Archivist.build(game)
	sync_doors(game)
	_bind_hero.call_deferred(game)


## Senu nasce depois das peças.
static func _bind_hero(game) -> void:
	if not is_instance_valid(game):
		return
	var ground: Node2D = game.get_meta("life_house_ground")
	ground.hero = game.player
	ground.game = game
	for enemy in game.get_tree().get_nodes_in_group(HouseEnemy.GROUP):
		enemy.target = game.player
	# Os inimigos também nascem depois: só agora se sabe se há alguém no Salão.
	sync_doors(game)
	# A morte vai ao disco na hora; as portas abertas, só numa torre. Quem recarrega sem ter
	# meditado acharia a sombra trancada: a figura espera do lado de fora, o registro não muda.
	var shade: Node2D = DeathShade.node(game)
	if shade != null and Plan.has_point(Layout.unproject(shade.position)):
		var tile := Layout.unproject(shade.position)
		var place := Plan.shade_place(tile, game.store.data)
		if place != tile:
			shade.position = Layout.iso(place)


static func _prop(game, ground: Node2D, data: Array) -> void:
	var art: Dictionary = Paint.column(data[0]) if data[0].begins_with("coluna_") else Bairros3D.entry(data[0])
	if art.is_empty():
		return
	var prop := Catacombs.CryptProp.new()
	prop.art = art
	prop.mirror = data[2]
	prop.solid = data[3]
	prop.position = Layout.iso(Plan.at(data[1])).round()
	game.actors.add_child(prop)
	prop.set_meta("life_house", data[1])
	if Plan.room_at(Plan.at(data[1])) == "vida_nicho":
		prop.add_to_group("life_house_niche")
	if not Plan.FIRES.has(data[0]):
		return
	var ember := Bairros3D.Glow.new()
	ember.add_to_group("bairro3d_tick")
	ember.radius = 15.0
	ember.position = Vector2(0, prop.top() + Plan.FIRES[data[0]])
	prop.add_child(ember)
	var flame := Crypt.Flame.new()
	flame.ground = ground
	flame.seed = Crypt.fire_seed(data[1])
	flame.size = Vector2(4, 6) if data[0] == "cata_lampada" else Vector2(9, 9)
	flame.position = Vector2(0, roundf(prop.top() + (1.0 if data[0] == "cata_lampada" else 3.0)))
	prop.add_child(flame)


static func _fixture(game, piece: String, tile: Vector2, label: String) -> Fixture:
	var item := Fixture.new()
	item.item_id = "vida_" + piece
	item.piece = piece
	item.label = label
	item.position = Layout.iso(tile)
	game.actors.add_child(item)
	return item


static func inside(game) -> bool:
	return is_instance_valid(game.player) and Plan.has_point(Layout.unproject(game.player.position))


## No mapa do caderno, Senu fica na porta do templo.
static func map_position() -> Vector2:
	return Layout.iso(Plan.TEMPLE["door"])


# ---------------------------------------------------------------- inimigos

static func _spawn(game, place: Dictionary) -> Node2D:
	if place["id"] in game.store.data["defeated"]:
		return null
	return _body(game, place["id"], place["kind"], Plan.at(place["tile"]))


static func _body(game, id: String, kind: String, tile: Vector2) -> Node2D:
	var enemy: VeilEnemy = ENEMIES[kind].new()
	enemy.enemy_id = id
	enemy.target = game.player
	enemy.position = Layout.iso(tile)
	# O saque antes do registro, como em port_demo._spawn_enemy.
	enemy.defeated.connect(Callable(game, "_drop_loot").bind(enemy))
	enemy.defeated.connect(Callable(game, "_on_enemy_defeated"))
	game.actors.add_child(enemy)
	return enemy


## Um nome errado na Ala dos Nomes acorda um Escriba junto à mesa. Só um de cada vez.
static func wake_scribe(game, tile: Vector2) -> Node2D:
	for enemy in game.get_tree().get_nodes_in_group(HouseEnemy.GROUP):
		if enemy.enemy_id == Plan.WOKEN and not enemy.dead:
			return null
	HouseEnemy._ensure_grid(game.actors)
	# Em pé no chão livre mais perto dali, nunca em cima de Senu.
	var place := tile
	var best := INF
	for spot: Vector2i in HouseEnemy._grid_ids:
		var far: float = Vector2(spot).distance_to(tile)
		if far < best and Layout.iso(Vector2(spot)).distance_to(game.player.position) > 70.0:
			best = far
			place = Vector2(spot)
	var scribe := _body(game, Plan.WOKEN, "escriba", place)
	scribe.awaken()
	return scribe


## Uma torre renovou os inimigos: repõe os vencidos daqui. O acordado volta a dormir.
static func renew(game, present: Dictionary) -> void:
	_clear_signs(game)
	Archivist.of(game).reset()
	for enemy in game.get_tree().get_nodes_in_group(HouseEnemy.GROUP):
		if enemy.enemy_id == Plan.WOKEN:
			enemy.queue_free()
	for place in Plan.ENEMY_PLACES:
		if not present.has(place["id"]):
			_spawn(game, place)


## Senu renasceu: fora da Casa, ou na torre dela, ninguém o espera fora do posto.
static func respawned(game) -> void:
	_send_home(game)


static func _send_home(game) -> void:
	_clear_signs(game)
	Archivist.of(game).reset()
	for enemy in game.get_tree().get_nodes_in_group(HouseEnemy.GROUP):
		if enemy.enemy_id == Plan.WOKEN:
			enemy.queue_free()
		else:
			enemy.go_home()


static func _clear_signs(game) -> void:
	for group in [InkSign.GROUP, GroundSeal.GROUP]:
		for one in game.get_tree().get_nodes_in_group(group):
			one.queue_free()


# ---------------------------------------------------------------- portas

## O caminho único: põe cada porta como o save manda. Seguro de chamar a qualquer hora.
static func sync_doors(game) -> void:
	var doors: Dictionary = game.get_meta("life_house_doors")
	Plan.present = present(game)
	for id in doors:
		var open := Plan.door_open(id, game.store.data)
		var door: Door = doors[id]["door"]
		if door.opened != open:
			door.set_open(open)
			if open and inside(game):
				Houses.sound(game, "door_open", door.global_position)
		doors[id]["item"].active = not open
		doors[id]["item"].queue_redraw()
	doors["registro"]["door"].set_sockets(Plan.sockets(game.store.data))
	var niche := Plan.door_open("nicho", game.store.data)
	game.get_meta("life_house_ground").show_niche(niche)
	for prop in game.get_tree().get_nodes_in_group("life_house_niche"):
		prop.visible = niche
	for item in game.get_tree().get_nodes_in_group("interactables"):
		if item is Fixture and item.piece == "ler_nicho":
			item.active = niche
	Puzzles.of(game).sync()
	Names.of(game).sync()


## Dos que as portas pedem em "world", os que estão no mundo.
static func present(game) -> Array:
	var out := []
	for entry in Plan.DOORS:
		out.append_array(entry["needs"].get("world", []).filter(func(id): return _in_world(game, [id])))
	return out


static func objective(game) -> String:
	return Plan.objective(game.store.data, awake(game))


## Algo que falta à próxima porta já existe no mundo, como item ou inimigo com o id da condição.
static func awake(game) -> bool:
	return _in_world(game, Plan.missing(game.store.data))


static func _in_world(game, left: Array) -> bool:
	return game.get_tree().get_nodes_in_group("interactables").any(func(item): return item.item_id in left) \
		or game.get_tree().get_nodes_in_group("enemies").any(func(enemy): return str(enemy.get("enemy_id")) in left) \
		# No escuro o Arquivista sai do grupo dos inimigos.
		or game.get_tree().get_nodes_in_group(HouseEnemy.GROUP).any(func(enemy): return enemy.enemy_id in left)


## O Ren diante da parede do Nicho: o nome dito derruba o reboco.
static func speak_niche(game) -> bool:
	game.store.data["flags"]["vida_ren"] = true
	sync_doors(game)
	game.hud.toast("A parede ouviu o nome que faltava", NOTE, 4)
	return true


# ---------------------------------------------------------------- interação

static func activate(game, item) -> bool:
	match item.piece:
		"templo":
			return travel(game, Plan.marker("arrival"))
		"saida":
			return travel(game, Plan.TEMPLE["outside"])
	var id: String = item.piece
	if id.begins_with("ler_"):
		var reading: Array = Plan.READINGS[id.trim_prefix("ler_")]
		game.hud.show_dialog(reading[2], reading[3])
		if id == "ler_registro":
			Names.of(game).clue_read()
		return true
	var door := Plan.door(id)
	if door.is_empty():
		return false
	var text: Array = door["ren_text"] if door.has("ren_text") and Souls.has(game.store.data, "ren") else door["text"]
	if door.has("quiet_text") and door["needs"]["collected"].all(func(wanted): return wanted in game.store.data["collected"]):
		text = door["quiet_text"]
	game.hud.show_dialog(text[0], text[1] + (Plan.sockets_text(game.store.data) if id == "registro" else ""))
	return true


## Escurece, muda Senu de lugar e clareia, como as portas das casas. Nada o fere no meio, quando ele
## não pode responder; clareada a tela, só vale a invulnerabilidade que ele já trazia.
static func travel(game, to: Vector2) -> bool:
	if game.house_busy or game.respawning or Sheut.refuses(game):
		return false
	game.house_busy = true
	game.player.controls_enabled = false
	game.player.velocity = Vector2.ZERO
	game.player.invulnerability_timer += SHELTER
	Houses.sound(game.player, "door_open", game.player.global_position)
	var fade: ColorRect = Houses._fade(game)
	var tween: Tween = game.create_tween()
	tween.tween_property(fade, "color:a", 1.0, FADE)
	tween.tween_callback(func(): arrive(game, to))
	tween.tween_property(fade, "color:a", 0.0, FADE)
	tween.tween_callback(func():
		game.house_busy = false
		game.player.invulnerability_timer = maxf(0.0, game.player.invulnerability_timer - SHELTER)
		if not game.opening_active:
			game.player.controls_enabled = true)
	return true


static func arrive(game, to: Vector2) -> void:
	game.player.velocity = Vector2.ZERO
	game.player.position = Layout.iso(to)
	game.current_room = "archive"
	(game.player.get_node("IsometricCamera") as Camera2D).reset_smoothing()
	if inside(game):
		# Com a tela ainda escura, para a primeira perseguição não travar um quadro.
		HouseEnemy._ensure_grid(game.actors)
	else:
		_clear_door(game)
		_send_home(game)


## Quem perseguia Senu quando ele entrou ficou parado diante da porta: volta ao posto antes de a
## tela clarear, com a vida que tinha.
static func _clear_door(game) -> void:
	for enemy in game.get_tree().get_nodes_in_group("enemies"):
		if not enemy is VeilEnemy or enemy.dead:
			continue
		var offset: Vector2 = enemy.global_position - game.player.global_position
		if Vector2(offset.x, offset.y / .7).length() < CLEAR_REACH:
			enemy.global_position = enemy._spawn_position
			enemy.state = VeilEnemy.State.WAIT
			enemy.velocity = Vector2.ZERO
			enemy.queue_redraw()
