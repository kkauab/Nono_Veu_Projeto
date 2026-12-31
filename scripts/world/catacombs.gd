extends RefCounted

## Catacumbas do Eco (A02, fase 6, entrega 1, 25/12/2026; desenho em docs/CATACUMBAS.md).
## Módulo próprio, como a Galeria dos Nomes: o Porto, a arena do Porteiro e a cena do limiar não
## mudam. O port_demo chama `build`, `renew`, `inside`, `map_position` e `objective`.
##
## O progresso fica em `collected` e `defeated`, como na Galeria, e só vai ao disco numa torre.

const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Ground = preload("res://scripts/world/catacombs_ground.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const Houses = preload("res://scripts/world/houses.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const CryptEnemy = preload("res://scripts/actors/crypt_enemy.gd")
const CryptErased = preload("res://scripts/actors/crypt_erased.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Puzzles = preload("res://scripts/world/catacombs_puzzles.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const SCRIPT_PATH := "res://scripts/world/catacombs.gd"

const FADE := .3
const RESTS := ["well_rest", "lament_rest"]
const MARKS := ["well", "banquet", "shadow", "voices", "lament", "tombs", "scripture"]
const NOTE := Color("c9bde8")
const GOLD := Color("dcc28c")
const VIOLET := Color("8a7fb8")
## Baixa o bastante para Senu, atrás dela, mostrar do peito para cima.
const MAZE_HEIGHT := 20
## A escada do limiar tem o pivô na quina da frente do buraco, como toda base pintada; o desenho
## continua no mesmo lugar da tela, deslocado por esta medida a partir de THRESHOLD["descend"].
const DESCENT_FRONT := Vector2(-28, 40)


## Escada, alavanca, grade, laje velada e pontos de leitura. O kind é o das peças de módulo
## (isle.gd devolve cada uma ao seu dono por `extra_activate`).
class CryptFixture extends PortInteractable:
	var piece := ""
	var handler: Script
	var destination := Vector2.ZERO

	func _ready() -> void:
		kind = "isle_altar"
		if piece == "veil":
			add_to_group("veiled_walls")
		elif piece == "lever":
			# A sombra vinda da Rotunda passa a grade e puxa o atalho (catacombs_puzzles.gd).
			add_to_group(Sheut.TARGETS)
		super._ready()

	func sheut_kind() -> String:
		return "lever"

	func promise_open(game) -> bool:
		return Puzzles.shortcut_open(game)

	func promise_kept(game) -> bool:
		return Plan.ID_SHORTCUT in game.store.data["collected"]

	func promise_undo(game) -> void:
		Puzzles.shortcut_undo(game)

	func extra_activate(game) -> bool:
		return handler != null and handler.activate(game, self)

	## O Ren (names_gallery.gd) alcançou a laje.
	func hear_name(game) -> bool:
		return piece == "veil" and active and handler.open_veil(game)

	func footprint() -> PackedVector2Array:
		match piece:
			"descend":
				# O buraco inteiro, atrás do pivô (a quina da frente).
				var hole := PackedVector2Array()
				for corner in [Vector2(-22, -9), Vector2(24, 14), Vector2(-28, 40), Vector2(-74, 17)]:
					hole.append(corner - DESCENT_FRONT)
				return hole
			"lever":
				return PackedVector2Array([Vector2(-14, -7), Vector2(0, -14), Vector2(12, -7), Vector2(0, 0)])
		return PackedVector2Array()

	func _draw() -> void:
		if highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 21, 0, TAU, 24, GOLD, 1)
			draw_set_transform(Vector2.ZERO)
		match piece:
			"descend":
				_draw_descent()
			"lever":
				_draw_lever()
			"ascend", "grate", "veil":
				pass
			_:
				# Um ponto de luz marca o que se pode ler.
				draw_rect(Rect2(-1, -22 + roundf(sin(time * 1.8)), 2, 2), Color(GOLD, .5 + .25 * sin(time * 2.4)))

	func _draw_lever() -> void:
		var art: Dictionary = Bairros3D.entry("mec_alavanca")
		if art.is_empty():
			draw_line(Vector2(0, 0), Vector2(-8, -21), Color("6b5236"), 3)
			return
		draw_texture(art["texture"], -Vector2(art["pivot"]))
		if not opened:
			draw_circle(_anchor(art, "pomo", Vector2(-8, -21)), 3, Color("609087"))

	## A escada do limiar: desce na direção de quem olha, e os degraus somem no escuro.
	func _draw_descent() -> void:
		draw_set_transform(-DESCENT_FRONT)
		var side := Vector2(23, 11.5)
		var along := Vector2(-52, 26)
		var hole := PackedVector2Array([-side, side, side + along, -side + along])
		for rim in Geometry2D.offset_polygon(hole, 6.0):
			draw_colored_polygon(rim, Color("6f6a5e"))
			draw_polyline(rim + PackedVector2Array([rim[0]]), Color("98907c"), 1)
		draw_colored_polygon(hole, Color("04080b"))
		for index in range(6, -1, -1):
			var start := along * (index / 9.0) + Vector2(0, index * 5.0)
			var tread := PackedVector2Array([-side + start, side + start, side + start + along / 9.0, -side + start + along / 9.0])
			var riser := PackedVector2Array([tread[3], tread[2], tread[2] + Vector2(0, 5), tread[3] + Vector2(0, 5)])
			var light := 1.0 - index / 7.0
			for shape in [[riser, Color("4e4c48")], [tread, Color("8b8472")]]:
				for part in Geometry2D.intersect_polygons(shape[0], hole):
					draw_colored_polygon(part, Color("04080b").lerp(shape[1], light))
		var breath := .10 + .05 * sin(time * 1.3)
		draw_colored_polygon(hole, Color(VIOLET, breath))
		draw_set_transform(Vector2.ZERO)


## Desenho preso à parede ou ao chão, abaixo dos atores: escada de chegada, porta e laje.
class WallPiece extends Node2D:
	var piece := ""
	var hero: Node2D
	var _time := 0.0
	var _tick := 0.0

	func _ready() -> void:
		z_index = -13
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_time += delta
		_tick -= delta
		if _tick <= 0.0 and is_instance_valid(hero) and hero.global_position.distance_to(global_position) < 700.0:
			_tick = .12
			queue_redraw()

	func _draw() -> void:
		match piece:
			"ascend":
				_stairs()
			"scripture":
				_scripture()
			"veil":
				_slab()

	## Degraus que sobem para longe, até a luz do limiar.
	func _stairs() -> void:
		var right := Vector2(96, 48)
		var back := Vector2(12, -6)
		for index in range(9):
			var foot := back * index + Vector2(0, -index * 7.0)
			var shade := index / 9.0
			draw_colored_polygon(PackedVector2Array([foot, foot + right, foot + right + Vector2(0, -7), foot + Vector2(0, -7)]), Color("4d4b49").lerp(Color("8d9aa6"), shade * .7))
			var top := foot + Vector2(0, -7)
			draw_colored_polygon(PackedVector2Array([top, top + right, top + right + back, top + back]), Color("7a7467").lerp(Color("c5d3dc"), shade * .8))
			draw_line(top, top + right, Color("98907c").lerp(Color("e6f0f2"), shade), 1)
		var last := back * 9 + Vector2(0, -63)
		var glow := .30 + .05 * sin(_time * 1.1)
		draw_colored_polygon(PackedVector2Array([last, last + right, last + right + Vector2(0, -34), last + Vector2(0, -34)]), Color(.68, .82, .90, glow))
		# A parede da esquerda acompanha a subida.
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, last, last + Vector2(0, -34), Vector2(0, -60)]), Color("45444a"))
		draw_line(Vector2(0, -60), last + Vector2(0, -34), Color("6b6a6e"), 2)

	func _on_left_wall(along: float, height: float) -> Vector2:
		return Vector2(-32, 16) * along + Vector2(0, -height)

	## Porta coberta de escrita: as linhas mudam enquanto se olha.
	func _scripture() -> void:
		var panel := func(from: float, to: float, low: float, high: float) -> PackedVector2Array:
			return PackedVector2Array([_on_left_wall(from, low), _on_left_wall(to, low), _on_left_wall(to, high), _on_left_wall(from, high)])
		draw_colored_polygon(panel.call(-1.25, 1.25, 0, 60), Color("5f594c"))
		draw_colored_polygon(panel.call(-1.4, 1.4, 54, 62), Color("7c7360"))
		draw_line(_on_left_wall(-1.4, 62), _on_left_wall(1.4, 62), Color("b3a481"), 2)
		draw_colored_polygon(panel.call(-1.0, 1.0, 0, 52), Color("1c1b22"))
		for row in range(9):
			var height := 47.0 - row * 5.0
			for column in range(13):
				var seed := posmod(row * 31 + column * 17 + int(_time * 1.5 + row * .37) * 7, 11)
				if seed < 3:
					continue
				var spot := _on_left_wall(-.88 + column * .147, height).round()
				var bright := seed == 3
				draw_rect(Rect2(spot, Vector2(1 + seed % 3, 2 if seed % 2 == 0 else 1)), Color("f0dca4") if bright else Color("8f7f9f", .75))
		draw_line(_on_left_wall(0, 0), _on_left_wall(0, 52), Color("0b0a0e"), 1)
		draw_colored_polygon(panel.call(-1.0, 1.0, 0, 52), Color(VIOLET, .06 + .04 * sin(_time * 1.7)))

	## A laje sem nome, na parede do nordeste da Galeria dos Nichos.
	func _slab() -> void:
		var wall := func(along: float, height: float) -> Vector2: return Vector2(32, 16) * along + Vector2(0, -height)
		draw_colored_polygon(PackedVector2Array([wall.call(-.62, 0), wall.call(.62, 0), wall.call(.62, 47), wall.call(-.62, 47)]), Color("37353d"))
		draw_colored_polygon(PackedVector2Array([wall.call(-.5, 1), wall.call(.5, 1), wall.call(.5, 44), wall.call(-.5, 44)]), Color("8b8494"))
		var glow := .30 + .18 * sin(_time * 2.1)
		draw_line(wall.call(-.5, 1), wall.call(.5, 1), Color(VIOLET.lightened(.35), glow + .2), 2)
		var ring := PackedVector2Array()
		for step in range(13):
			var angle := step * TAU / 12.0
			ring.append(wall.call(cos(angle) * .2, 27 + sin(angle) * 11))
		draw_polyline(ring, Color("5d5668"), 1)
		draw_line(wall.call(-.2, 14), wall.call(.2, 14), Color("5d5668"), 1)


## Peça 3D+2D de Kauã com base própria: ordenada pelo centro da base, esmaece com Senu atrás.
class CryptProp extends Node2D:
	var art: Dictionary
	var mirror := false
	var solid := true
	## De pé na água rasa: a lâmina cobre os últimos pixels da base.
	var wet := false
	var _foot := PackedVector2Array()
	var _shift := Vector2.ZERO
	static var _waterlines := {}
	var _hero: Node2D
	var _target := 1.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_to_group("bairro3d_tick")
		var used: Rect2i = (art["image"] as Image).get_used_rect()
		var pivot: Vector2i = art["pivot"]
		# O pivô é o canto da frente da base; o resto dela sobe para os dois lados.
		var left := float(pivot.x - used.position.x)
		var right := float(used.end.x - pivot.x)
		if mirror:
			var swap := left
			left = right
			right = swap
		# Nem toda arte chega ao pivô: ela desce até o ponto mais baixo tocar o canto da frente,
		# senão a sombra sobra embaixo e a peça parece flutuar.
		_shift = Vector2((left - right) * .5, (left + right) * .25 + pivot.y + 1 - used.end.y)
		if not solid:
			return
		for corner in [Vector2.ZERO, Vector2(right, -right * .5), Vector2(right - left, -(right + left) * .5), Vector2(-left, -left * .5)]:
			_foot.append((corner - Vector2((right - left) * .5, -(right + left) * .25)) * .9)
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 6
		var collider := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = _foot
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		add_to_group("world_obstacles")

	func blocks_ground_point(point: Vector2, clearance := 0.0) -> bool:
		return Block.touches(_foot, to_local(point), clearance)

	## Altura do topo da figura, para a chama.
	func top() -> float:
		return _shift.y + (art["image"] as Image).get_used_rect().position.y - art["pivot"].y

	## Os pixels de baixo de cada coluna da base, na cor da água, e uma linha de espuma por cima.
	static func _waterline(piece: Dictionary) -> Texture2D:
		if _waterlines.has(piece["name"]):
			return _waterlines[piece["name"]]
		var image: Image = piece["image"]
		var used := image.get_used_rect()
		var veil := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
		for x in range(used.position.x, used.end.x):
			for y in range(used.end.y - 1, used.position.y - 1, -1):
				if image.get_pixel(x, y).a < .5:
					continue
				if y >= used.end.y - 6 - absf(x - piece["pivot"].x) * .5:
					for depth in range(4):
						veil.set_pixel(x, y - depth, CryptEnemy.WATER)
					veil.set_pixel(x, y - 4, CryptEnemy.FOAM)
				break
		_waterlines[piece["name"]] = ImageTexture.create_from_image(veil)
		return _waterlines[piece["name"]]

	func _draw() -> void:
		if _foot.size() == 4:
			for rim in Geometry2D.offset_polygon(_foot, 2.0):
				draw_colored_polygon(rim, Color(.01, .02, .03, .3))
		draw_set_transform(_shift, 0, Vector2(-1 if mirror else 1, 1))
		draw_texture(art["texture"], -Vector2(art["pivot"]))
		if wet:
			draw_texture(_waterline(art), -Vector2(art["pivot"]))
		draw_set_transform(Vector2.ZERO)

	## Chamado dez vezes por segundo pelo relógio dos bairros, só na tela.
	func tick(_delta: float) -> void:
		if not is_instance_valid(_hero):
			_hero = get_tree().get_first_node_in_group("player") as Node2D
		_target = 1.0
		if is_instance_valid(_hero):
			var offset := _hero.global_position - global_position - _shift
			if mirror:
				offset.x = -offset.x
			if _hero.global_position.y < global_position.y:
				var image: Image = art["image"]
				# O peito ou os pés atrás da peça: a cabeça das Duas Vozes escondia as pernas no caminho do nicho.
				for lift in [20, 6]:
					var pixel := Vector2i(offset.round()) + (art["pivot"] as Vector2i) - Vector2i(0, lift)
					if Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > .5:
						_target = .45
		if not is_equal_approx(modulate.a, _target) and not Bairros3D.Ticker.fading.has(self):
			Bairros3D.Ticker.fading.append(self)


## Um pedaço de pedra de até um tile, ordenado pelo centro: leitos, mesa, parapeito e a rocha
## entre os corredores da Galeria dos Nichos.
class Block extends Node2D:
	var size := Vector2.ONE
	var height := 12.0
	var color := Color("857a69")
	var cushion := false
	var niches := false
	var show_front := true
	var show_side := true
	## Bordas de trás do tampo que dão para fora do conjunto.
	var edge_back := true
	var edge_left := true
	var solid := true
	var number := 0
	var _foot := PackedVector2Array()
	const OUTLINE := Color("14131a")

	static func touches(foot: PackedVector2Array, local: Vector2, clearance: float) -> bool:
		if foot.is_empty():
			return false
		if Geometry2D.is_point_in_polygon(local, foot):
			return true
		for edge in range(foot.size()):
			if local.distance_to(Geometry2D.get_closest_point_to_segment(local, foot[edge], foot[(edge + 1) % foot.size()])) < clearance:
				return true
		return false

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var x := Vector2(32, 16) * size.x * .5
		var y := Vector2(-32, 16) * size.y * .5
		_foot = PackedVector2Array([-x - y, x - y, x + y, -x + y])
		if not solid:
			return
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 6
		var collider := CollisionShape2D.new()
		var shape := ConvexPolygonShape2D.new()
		shape.points = _foot
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		add_to_group("world_obstacles")

	func blocks_ground_point(point: Vector2, clearance := 0.0) -> bool:
		return touches(_foot, to_local(point), clearance)

	## Quadrilátero solto: entra no lote dos vizinhos, ao contrário de um polígono.
	func _quad(points: PackedVector2Array, tone: Color) -> void:
		draw_primitive(points, PackedColorArray([tone, tone, tone, tone]), PackedVector2Array())

	func _draw() -> void:
		var up := Vector2(0, -height)
		# _foot: fundo, direita, frente, esquerda.
		if show_front:
			_face(_foot[3], _foot[2], color)
		if show_side:
			_face(_foot[2], _foot[1], color.darkened(.26))
		var top := PackedVector2Array([_foot[0] + up, _foot[1] + up, _foot[2] + up, _foot[3] + up])
		var face := color.lightened(.10) if not niches else color.darkened(.34)
		_quad(top, face)
		_grain(top, face)
		if niches:
			_border(top, face.lightened(.07), .16)
		if cushion:
			var pad := PackedVector2Array()
			for corner in top:
				pad.append(corner.lerp(up, .14) + Vector2(0, -2))
			_quad(PackedVector2Array([pad[3], pad[2], pad[2] + Vector2(0, 2), pad[3] + Vector2(0, 2)]), Color("4a2623"))
			_quad(PackedVector2Array([pad[2], pad[1], pad[1] + Vector2(0, 2), pad[2] + Vector2(0, 2)]), Color("3b1e1d"))
			_quad(pad, Color("6d3b34"))
			for stripe in [.22, .78]:
				draw_line(pad[0].lerp(pad[1], stripe), pad[3].lerp(pad[2], stripe), Color("a5744a"), 1)
			draw_line(pad[3], pad[2], Color("8d4c40"), 1)
		elif not niches and size.x > .5 and size.y > .5:
			_border(top, face.darkened(.16), .12)
		if show_front:
			draw_line(top[3], top[2], color.lightened(.26), 1)
		if show_side:
			draw_line(top[2], top[1], color.lightened(.16), 1)
		# A rocha segue as paredes, sem contorno; o parapeito do poço é um anel só, sem emendas.
		if niches or minf(size.x, size.y) < .5:
			return
		# O mesmo contorno escuro das peças de Kauã.
		for side in [[edge_back, top[0], top[1]], [edge_left, top[3], top[0]], [show_front, _foot[3], _foot[2]], [show_side, _foot[2], _foot[1]],
				[show_front and edge_left, _foot[3], top[3]], [show_side and edge_back, _foot[1], top[1]]]:
			if side[0]:
				draw_line(side[1], side[2], OUTLINE, 1)

	## Uma faixa por dentro das bordas de fora do tampo.
	func _border(top: PackedVector2Array, tone: Color, inset: float) -> void:
		var x := top[1] - top[0]
		var y := top[3] - top[0]
		var a := inset if edge_left else 0.0
		var b := 1.0 - (inset if show_side else 0.0)
		var c := inset if edge_back else 0.0
		var d := 1.0 - (inset if show_front else 0.0)
		for side in [[edge_back, Vector2(a, inset), Vector2(b, inset)], [show_front, Vector2(a, 1.0 - inset), Vector2(b, 1.0 - inset)],
				[edge_left, Vector2(inset, c), Vector2(inset, d)], [show_side, Vector2(1.0 - inset, c), Vector2(1.0 - inset, d)]]:
			if side[0]:
				draw_line(top[0] + x * side[1].x + y * side[1].y, top[0] + x * side[2].x + y * side[2].y, tone, 1)

	## Grão da pedra: pontos claros e escuros, sempre os mesmos.
	func _grain(top: PackedVector2Array, tone: Color) -> void:
		var x := top[1] - top[0]
		var y := top[3] - top[0]
		for index in range(ceili(size.x * size.y * 12.0)):
			var spot := (top[0] + x * fposmod(number * .371 + index * .618, .94) + y * fposmod(number * .173 + index * .414, .94)).round()
			var wide := 1 + (index + number) % 3
			_quad(PackedVector2Array([spot, spot + Vector2(wide, 0), spot + Vector2(wide, 1), spot + Vector2(0, 1)]), tone.lightened(.10) if index % 3 == 0 else tone.darkened(.14))

	func _face(a: Vector2, b: Vector2, tone: Color) -> void:
		var up := Vector2(0, -height)
		_quad(PackedVector2Array([a, b, b + up, a + up]), tone)
		draw_line(a, b, tone.darkened(.45), 1)
		if not niches:
			return
		var spot := func(u: float, h: float) -> Vector2: return a.lerp(b, u) + Vector2(0, -h)
		var low := height * .16
		var high := height * .84
		var middle := roundf(height * .52)
		_quad(PackedVector2Array([spot.call(.14, low - 1), spot.call(.86, low - 1), spot.call(.86, high + 1), spot.call(.14, high + 1)]), tone.darkened(.4))
		var sealed := number % 3 != 0
		_quad(PackedVector2Array([spot.call(.18, low), spot.call(.82, low), spot.call(.82, high), spot.call(.18, high)]), Color("8d8471").darkened(.1) if sealed else Color("0a1014"))
		if sealed:
			draw_line(spot.call(.34, middle + 1), spot.call(.68, middle + 1), Color("8a4f36"), 1)
			if number % 2 == 0:
				draw_line(spot.call(.34, middle - 2), spot.call(.52, middle - 2), Color("8a4f36"), 1)
		else:
			var bone := (spot.call(.4, low + 4) as Vector2).round()
			_quad(PackedVector2Array([bone, bone + Vector2(4, 0), bone + Vector2(4, 3), bone + Vector2(0, 3)]), Color("8c826e"))


## Senu com os pés na água rasa do Nível Alagado.
class Wade extends Node2D:
	func _process(_delta: float) -> void:
		var hero := get_parent() as SenuPlayer
		visible = not hero.dead and Plan.is_shallow(Layout.unproject(hero.global_position))

	func _draw() -> void:
		CryptEnemy.wade(self)


## As vozes do poço: pontos claros que sobem devagar e somem.
class WellVoices extends Node2D:
	var hero: Node2D
	var _motes: Array = []
	var _clock := 0.0

	func _process(delta: float) -> void:
		if not is_instance_valid(hero) or hero.global_position.distance_to(global_position) > 520.0:
			return
		_clock += delta
		if _clock > .28:
			_clock = 0.0
			_motes.append({"at": Vector2(randf_range(-52, 52), randf_range(-4, 14)), "age": 0.0, "life": randf_range(1.8, 3.2), "gold": randf() < .3})
		for mote in _motes:
			mote["age"] += delta
			mote["at"] += Vector2(sin(mote["age"] * 2.0 + mote["life"]) * 5.0, -16.0) * delta
		_motes = _motes.filter(func(mote: Dictionary) -> bool: return mote["age"] < mote["life"])
		queue_redraw()

	func _draw() -> void:
		for mote in _motes:
			var t: float = mote["age"] / mote["life"]
			draw_rect(Rect2((mote["at"] as Vector2).round(), Vector2(1, 2)), Color(GOLD if mote["gold"] else VIOLET.lightened(.3), sin(t * PI) * .8))


# ---------------------------------------------------------------- montagem

static func build(game) -> void:
	var handler: Script = load(SCRIPT_PATH)
	var ground := Ground.new()
	ground.revealed = _has(game, Plan.ID_VEIL)
	game.world_stage.add_child(ground)
	game.set_meta("catacombs_ground", ground)
	for prop in Plan.PROPS:
		_prop(game, prop)
	for block in Plan.BLOCKS:
		_block_run(game, block[0], block[1], block[2], block[3])
	_build_maze(game)
	var voices := WellVoices.new()
	voices.position = Layout.iso(Plan.at(Vector2(Plan.WELL.position) + Vector2.ONE))
	game.actors.add_child(voices)
	for id in RESTS:
		game.checkpoints[id] = Plan.marker(id + "_spawn")
		game._add_item(id, "shrine", Plan.marker(id), "Meditar · salvar e renovar inimigos")
	for id in Plan.NOUS:
		game._add_item(id, "nous", Plan.marker(id), "Recolher Fragmento de Nous")
	for id in MARKS:
		_fixture(game, handler, "cata_" + id, id, Plan.marker(id), Plan.LABELS[id])
	var descent := _fixture(game, handler, "cata_descida", "descend", Plan.THRESHOLD["descend"], "Descer às Catacumbas")
	descent.destination = Plan.marker("arrival")
	descent.position += DESCENT_FRONT
	_fixture(game, handler, "cata_subida", "ascend", Plan.marker("ascend"), "Subir ao limiar").destination = Plan.THRESHOLD["outside"]
	_wall_piece(game, "ascend", Vector2(4.5, -7.5))
	_wall_piece(game, "scripture", Vector2(-9.5, 41))
	_build_shortcut(game, handler)
	Puzzles.build(game)  # entrega 2: os enigmas do Sheut
	if ground.revealed:
		_furnish_secret(game)
	else:
		_fixture(game, handler, Plan.ID_VEIL, "veil", Plan.marker("veil"), Plan.LABELS["veil"])
		game.set_meta("catacombs_slab", _wall_piece(game, "veil", Vector2(-13, -1.5)))
	for spawn in Plan.ENEMIES:
		_spawn(game, spawn)
	_bind_hero.call_deferred(game, [ground, voices])
	load("res://scripts/world/sisters_encounter.gd").build(game)  # o chefe da Tumba
	load("res://scripts/world/catacombs_life.gd").build(game)  # vida: pegadas, gota, poço, bichos


## Senu nasce depois das peças: quem o observa ou persegue recebe a referência no quadro seguinte.
static func _bind_hero(game, watchers: Array) -> void:
	if not is_instance_valid(game):
		return
	for node in watchers + game.get_tree().get_nodes_in_group("crypt_wall_pieces"):
		if is_instance_valid(node):
			node.hero = game.player
	game.player.add_child(Wade.new())
	for enemy in game.get_tree().get_nodes_in_group("enemies"):
		if Plan.has_point(Layout.unproject(enemy.position)):
			enemy.target = game.player
	_free_shade(game)
	if inside(game):
		CryptEnemy._ensure_grid(game.actors)


## A morte vai ao disco na hora; a laje aberta e a vitória sobre o Porteiro, só numa torre. Quem
## recarrega sem ter meditado acharia a sombra atrás de uma porta fechada: ela espera do lado de
## fora. Só a figura muda de lugar; o registro continua igual.
static func _free_shade(game) -> void:
	var shade: Node2D = DeathShade.node(game)
	if shade == null:
		return
	var tile := Layout.unproject(shade.position)
	if not Plan.has_point(tile):
		return
	if not game.store.data["flags"].get("boss", false):
		shade.position = Layout.iso(Plan.SHADE_WAITS["door"])
	elif not Plan.tiles(_has(game, Plan.ID_VEIL)).has(Vector2i(tile.round())):
		shade.position = Layout.iso(Plan.at(Plan.SHADE_WAITS["slab"]))
	Puzzles.free_shade(game)


static func _build_maze(game) -> void:
	var solids := Plan.maze_solids()
	var tone := Color(Plan.room("cata_nichos")["color"])
	for tile: Vector2i in solids:
		var cube := Block.new()
		cube.height = MAZE_HEIGHT
		cube.color = tone
		cube.niches = true
		# A colisão da rocha são as bordas do chão (catacombs_ground.gd).
		cube.solid = false
		cube.show_front = not solids.has(tile + Vector2i(0, 1))
		cube.show_side = not solids.has(tile + Vector2i(1, 0))
		cube.edge_back = not solids.has(tile + Vector2i(0, -1))
		cube.edge_left = not solids.has(tile + Vector2i(-1, 0))
		cube.number = posmod(tile.x * 7 + tile.y * 13, 97)
		cube.position = Layout.iso(Vector2(tile))
		game.actors.add_child(cube)


## Um retângulo de pedra em pedaços de até um tile, cada um com a sua profundidade.
static func _block_run(game, rect: Rect2, height: float, color: Color, cushion: bool) -> void:
	var columns := maxi(1, ceili(rect.size.x - .01))
	var rows := maxi(1, ceili(rect.size.y - .01))
	var piece := Vector2(rect.size.x / columns, rect.size.y / rows)
	for column in range(columns):
		for row in range(rows):
			var block := Block.new()
			block.size = piece
			block.height = height
			block.color = color
			block.cushion = cushion
			block.show_front = row == rows - 1
			block.show_side = column == columns - 1
			block.edge_back = row == 0
			block.edge_left = column == 0
			block.number = posmod(column * 7 + row * 13 + int(rect.position.x * 5), 97)
			block.position = Layout.iso(Plan.at(rect.position + piece * Vector2(column + .5, row + .5)))
			game.actors.add_child(block)


static func _prop(game, data: Array) -> void:
	var art: Dictionary = Bairros3D.entry(data[0])
	if art.is_empty():
		return
	var prop := CryptProp.new()
	prop.art = art
	prop.mirror = data[2]
	prop.solid = data[3]
	prop.wet = Plan.is_shallow(Plan.at(data[1]))
	prop.position = Layout.iso(Plan.at(data[1])).round()
	game.actors.add_child(prop)
	if data[0] in ["sinos_braseiro", "sinos_braseiro_b", "soter_braseiro", "cata_lampada"]:
		var ember := Bairros3D.Glow.new()
		ember.add_to_group("bairro3d_tick")
		ember.radius = 15.0
		ember.position = Vector2(0, prop.top() + (3.0 if data[0] == "cata_lampada" else 5.0))
		prop.add_child(ember)


static func _fixture(game, handler: Script, id: String, piece: String, tile: Vector2, label: String) -> CryptFixture:
	var item := CryptFixture.new()
	item.item_id = id
	item.piece = piece
	item.handler = handler
	item.label = label
	item.position = Layout.iso(tile)
	game.actors.add_child(item)
	return item


static func _wall_piece(game, piece: String, tile: Vector2) -> WallPiece:
	var node := WallPiece.new()
	node.piece = piece
	node.position = Layout.iso(Plan.at(tile))
	node.add_to_group("crypt_wall_pieces")
	game.world_stage.add_child(node)
	return node


static func _build_shortcut(game, handler: Script) -> void:
	var open := _has(game, Plan.ID_SHORTCUT)
	var a := Layout.iso(Plan.at(Plan.GRATE["a"]))
	var b := Layout.iso(Plan.at(Plan.GRATE["b"]))
	var gate := PortGate.new()
	gate.name = "GradeDoLamento"
	# Mesma medida e direção da grade do aqueduto: usa a arte dela.
	gate.gate_id = "aqueduct"
	gate.position = (a + b) * .5
	gate.end_a = a - gate.position
	gate.end_b = b - gate.position
	gate.opened = open
	game.actors.add_child(gate)
	game.set_meta("catacombs_gate", gate)
	var lever := _fixture(game, handler, Plan.ID_SHORTCUT, "lever", Plan.marker("lever"), "Erguer a grade")
	lever.opened = open
	lever.active = not open
	_fixture(game, handler, "cata_grade", "grate", Plan.marker("grate"), Plan.LABELS["grate"]).active = not open


## O que só existe depois de a laje cair: peças, Nous e o Apagado que guarda o nicho.
static func _furnish_secret(game) -> void:
	for prop in Plan.SECRET_PROPS:
		_prop(game, prop)
	game._add_item(Plan.SECRET_NOUS, "nous", Plan.marker(Plan.SECRET_NOUS), "Recolher o Nous escondido")
	_connect_enemy(game, CryptErased.new(), Plan.ERASED, "keeper")
	# As peças do nicho entram na grade dos passos na próxima perseguição.
	CryptEnemy._grid = null


static func _spawn(game, spawn: Dictionary) -> void:
	_connect_enemy(game, CryptEnemy.new(), spawn, spawn["archetype"])


static func _connect_enemy(game, enemy: VeilEnemy, spawn: Dictionary, archetype: String) -> void:
	if spawn["id"] in game.store.data["defeated"]:
		enemy.free()
		return
	enemy.enemy_id = spawn["id"]
	enemy.archetype = archetype
	enemy.target = game.player
	enemy.position = Layout.iso(Plan.at(spawn["tile"]))
	# O saque antes do registro, como em port_demo._spawn_enemy.
	enemy.defeated.connect(Callable(game, "_drop_loot").bind(enemy))
	enemy.defeated.connect(Callable(game, "_on_enemy_defeated"))
	game.actors.add_child(enemy)


## Uma torre renovou os inimigos: repõe os vencidos daqui.
static func renew(game, present: Dictionary) -> void:
	for spawn in Plan.ENEMIES:
		if not present.has(spawn["id"]):
			_spawn(game, spawn)
	var sisters: Node = load("res://scripts/world/sisters_encounter.gd").node(game)
	if sisters != null:
		sisters.renew()


# ---------------------------------------------------------------- estado

static func inside(game) -> bool:
	return is_instance_valid(game.player) and Plan.has_point(Layout.unproject(game.player.position))


## No mapa do caderno, Senu fica na escada do limiar até a página própria (entrega 4).
static func map_position() -> Vector2:
	return Layout.iso(Plan.THRESHOLD["descend"])


static func objective(game) -> String:
	return Plan.objective(game.store.data["collected"], game.store.data["defeated"])


static func _has(game, id: String) -> bool:
	return id in game.store.data["collected"]


# ---------------------------------------------------------------- interação

static func activate(game, item) -> bool:
	match item.piece:
		"descend":
			return travel(game, item.destination)
		"ascend":
			return travel(game, item.destination)
		"lever":
			if not game.store.collect(Plan.ID_SHORTCUT, 0):
				return false
			item.opened = true
			item.active = false
			item.queue_redraw()
			game.get_meta("catacombs_gate").open()
			for other in game.get_tree().get_nodes_in_group("interactables"):
				if other is CryptFixture and other.piece == "grate":
					other.active = false
			_sound(item, "door_open")
			game.call("_save")
			game.hud.toast("A grade cedeu · a Capela agora se liga à Rotunda do Poço", GOLD, 5)
			return true
		"veil":
			var text: Array = Plan.TEXTS["veil_ren" if Souls.has(game.store.data, "ren") else "veil"]
			game.hud.show_dialog(text[0], text[1])
			return true
		"grate":
			# Do lado da Capela a tranca está à vista.
			if Layout.unproject(game.player.position).y > Plan.at(Plan.GRATE["a"]).y:
				var inner: Array = Plan.TEXTS["grate_inside"]
				game.hud.show_dialog(inner[0], inner[1])
				return true
	if Puzzles.reads(game, item):
		return true
	if not Plan.TEXTS.has(item.piece):
		return false
	game.hud.show_dialog(Plan.TEXTS[item.piece][0], Plan.TEXTS[item.piece][1])
	return true


## O Ren derruba a laje: o chão do nicho aparece e o Apagado que o guarda também.
static func open_veil(game) -> bool:
	if not game.store.collect(Plan.ID_VEIL, 0):
		return false
	for item in game.get_tree().get_nodes_in_group("veiled_walls"):
		# O grupo também guarda a parede do Nicho da Casa da Vida.
		if not item is CryptFixture:
			continue
		item.active = false
		item.queue_free()
	var slab: Variant = game.get_meta("catacombs_slab")
	if is_instance_valid(slab):
		slab.queue_free()
	var ground: Node2D = game.get_meta("catacombs_ground")
	ground.revealed = true
	ground.rebuild()
	Puzzles.refresh_ground(game)
	_furnish_secret(game)
	_sound(game.player, "door_open")
	game.hud.toast("A laje sem nome se abriu", NOTE, 4)
	return true


## Escurece, muda Senu de lugar e clareia, como as portas das casas.
static func travel(game, to: Vector2) -> bool:
	if game.house_busy or game.respawning or Sheut.refuses(game):
		return false
	game.house_busy = true
	game.player.controls_enabled = false
	game.player.velocity = Vector2.ZERO
	_sound(game.player, "door_open")
	var fade: ColorRect = Houses._fade(game)
	var tween: Tween = game.create_tween()
	tween.tween_property(fade, "color:a", 1.0, FADE)
	tween.tween_callback(func(): arrive(game, to))
	tween.tween_property(fade, "color:a", 0.0, FADE)
	tween.tween_callback(func():
		game.house_busy = false
		if not game.opening_active:
			game.player.controls_enabled = true)
	return true


static func arrive(game, to: Vector2) -> void:
	game.player.velocity = Vector2.ZERO
	game.player.position = Layout.iso(to)
	var camera: Camera2D = game.player.get_node_or_null("IsometricCamera")
	if camera != null:
		camera.reset_smoothing()
	game.current_room = "a02"
	# Com a tela ainda escura, para a primeira perseguição não travar um quadro.
	if inside(game):
		CryptEnemy._ensure_grid(game.actors)
		return
	_send_home(game)


## Senu renasceu: numa torre daqui, nada muda; lá fora, quem o perseguia volta ao posto.
static func respawned(game) -> void:
	if not inside(game):
		_send_home(game)


static func _send_home(game) -> void:
	for enemy in game.get_tree().get_nodes_in_group("crypt_enemies"):
		enemy.go_home()


static func _sound(at: Node2D, bank: String) -> void:
	if Sfx.has_bank(bank):
		Sfx.play(at, bank, at.global_position)
