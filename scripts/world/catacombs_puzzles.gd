extends RefCounted

## Catacumbas do Eco, entrega 2: os três enigmas do Sheut (docs/CATACUMBAS.md).
## (a) Câmara da Sombra: o pedestal entrega a alma; a sombra passa a grade e puxa a alavanca.
## (b) Nível Alagado: a sombra cruza a água funda até a placa da ilha; a pedra sobe.
## (c) Salão das Duas Vozes: o corpo pesa na placa do que foi, a sombra pisa a do que seria;
##     cumprida, a promessa rompe o lacre da Tumba das Irmãs.
## A mecânica é de soul_sheut.gd; aqui ficam as peças, o contrato delas (`sheut_targets`),
## a migração dos saves de antes do lacre e a sombra da morte que ficou atrás de uma peça.
## Nada grava: tudo vai a `collected`, que só chega ao disco numa torre.

const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Sheut = preload("res://scripts/progression/soul_sheut.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const Bairros3D = preload("res://scripts/world/bairros_3d.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const DeathShade = preload("res://scripts/world/death_shade.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const SCRIPT_PATH := "res://scripts/world/catacombs_puzzles.gd"

const GOLD := Color("dcc28c")
const NOTE := Color("c9bde8")
const VIOLET := Color("8a7fb8")
const STONE := Color("8c8574")
const LINEN := Color("d6c69c")
## Raio de chão (px, medida do Sheut.weighs) em que uma placa sente o peso: o tile inteiro.
const PLATE_REACH := 15.0
## As placas das Duas Vozes são lajes inteiras (52 × 26 px): o peso conta em quase toda a face.
const VOICE_REACH := 20.0
const OFFERING_COINS := 40
const OFFERING_XP := 30
const VOICES_XP := 30
const RITE_SECONDS := 2.5
## Antes da frase, o cenário fala: a metade sem peso chama e a cabeça A sussurra.
const HINT_AFTER := 3
const WHISPER := [preload("res://assets/audio/dialogue_babble/fisherman_sad_passage_02.wav"),
	preload("res://assets/audio/dialogue_babble/fisherman_sad_passage_04.wav"), preload("res://assets/audio/dialogue_babble/fisherman_sad_passage_05.wav")]


# ---------------------------------------------------------------- peças

## Alavanca da Câmara, oferenda do afogado e pontos de leitura dos enigmas.
class Fixture extends PortInteractable:
	var piece := ""
	var handler: Script
	## A sombra puxou e o corpo ainda não: o pomo pisca em ouro.
	var promised := false

	func _ready() -> void:
		kind = "isle_altar"
		if piece == "shadow_lever":
			add_to_group(Sheut.TARGETS)
		super._ready()

	func extra_activate(game) -> bool:
		return handler != null and handler.activate(game, self)

	func footprint() -> PackedVector2Array:
		if piece == "shadow_lever":
			return PackedVector2Array([Vector2(-14, -7), Vector2(0, -14), Vector2(12, -7), Vector2(0, 0)])
		return PackedVector2Array()

	func sheut_kind() -> String:
		return "lever"

	func promise_open(game) -> bool:
		return handler.lever_open(game, self)

	func promise_kept(game) -> bool:
		return Plan.ID_SHADOW_GRATE in game.store.data["collected"]

	func promise_undo(game) -> void:
		handler.lever_undo(game, self)

	func _draw() -> void:
		if highlighted:
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 21, 0, TAU, 24, GOLD, 1)
			draw_set_transform(Vector2.ZERO)
		match piece:
			"shadow_lever":
				var art: Dictionary = Bairros3D.entry("mec_alavanca")
				if art.is_empty():
					draw_line(Vector2(0, 0), Vector2(-8 if not opened else 8, -21), Color("6b5236"), 3)
					return
				draw_texture(art["texture"], -Vector2(art["pivot"]))
				var knob := _anchor(art, "pomo", Vector2(-8, -21))
				if promised:
					draw_circle(knob, 3, GOLD.lerp(Color("fff0c4"), .5 + .5 * sin(time * 9.0)))
				elif not opened:
					draw_circle(knob, 3, Color("609087"))
			"offering":
				if opened:
					return
				var jars: Dictionary = Bairros3D.entry("cata_canopos")
				if not jars.is_empty():
					draw_set_transform(Vector2(0, 2), 0, Vector2(.62, .62))
					draw_texture(jars["texture"], -Vector2(jars["pivot"]))
					draw_set_transform(Vector2.ZERO)
				for spot in [Vector2(-7, -1), Vector2(6, 0), Vector2(-2, 2)]:
					draw_rect(Rect2(spot, Vector2(2, 1)), Color(GOLD, .6 + .4 * sin(time * 3.0 + spot.x)))
			_:
				# Um ponto de luz marca o que se pode ler, como nas outras salas.
				draw_rect(Rect2(-1, -22 + roundf(sin(time * 1.8)), 2, 2), Color(GOLD, .5 + .25 * sin(time * 2.4)))


## Grade que a sombra atravessa (grupo `sheut_bars`). Quem passa atrás de um pilar ou das barras
## continua à vista: o pedaço da frente fica translúcido, como as peças de Kauã.
class ShadeGate extends PortGate:
	var game: Node
	var _clock := 0.0

	func _ready() -> void:
		super._ready()
		add_to_group(Sheut.BARS)

	func _process(delta: float) -> void:
		_clock -= delta
		if _clock > 0.0 or game == null:
			return
		_clock = .1
		var watchers: Array = []
		if is_instance_valid(game.player):
			watchers.append(game.player.global_position)
		var sheut: Node = Sheut.of(game)
		if sheut != null and is_instance_valid(sheut.shadow):
			watchers.append(sheut.shadow.global_position)
		for child in get_children():
			if not child is Node2D or child is CollisionShape2D:
				continue
			var behind := false
			for at: Vector2 in watchers:
				var offset: Vector2 = at - child.global_position
				if offset.y < 0.0 and offset.y > -78.0 and absf(offset.x) < 18.0:
					behind = true
			child.modulate.a = .4 if behind else 1.0


## O lacre da Tumba: três cordas de linho entre dois marcos de pedra mais altos que Senu e, no
## meio da passagem, preso nelas, um disco de barro com duas bocas costuradas. Aberto, as cordas
## pendem cortadas e cada marco guarda ao pé a sua metade do disco.
class TombSeal extends PortGate:
	## Os marcos ficam um pouco para dentro da passagem, com a base inteira no chão.
	const POSTS := [.08, .92]
	## O poste direito do lacre de Kauã (mec_selo.png), recortado em faixas para deixar de fora a
	## ponte até o disco; a do fuste se repete para o marco crescer sem ampliar a arte:
	## [recorte na textura, canto relativo ao pé do marco].
	const POST_CUTS := [[Rect2(103, 130, 19, 12), Vector2(-7, -47)], [Rect2(105, 142, 17, 8), Vector2(-5, -35)],
		[Rect2(105, 142, 17, 8), Vector2(-5, -27)], [Rect2(105, 142, 17, 8), Vector2(-5, -19)], [Rect2(101, 150, 21, 16), Vector2(-9, -11)]]
	## Altura das cordas nos marcos: ombro, peito e joelho de Senu.
	const ROPES := [34.0, 25.0, 14.0]
	const SAG := 2.0
	const DISC_UP := 22
	const DISC := Vector2i(17, 15)
	## A segunda corda, na passagem da Porta das Inscrições, não tem disco.
	var plain := false
	## Quanto das cordas já se atou, dos dois marcos para o meio (sisters_encounter.gd).
	var tied := 1.0
	static var _discs := {}

	func _ready() -> void:
		super._ready()
		var stone := StaticBody2D.new()
		stone.name = "Pedra"
		stone.collision_layer = 1
		stone.collision_mask = 6
		for foot in POSTS.map(_base):
			var collider := CollisionShape2D.new()
			var shape := ConvexPolygonShape2D.new()
			shape.points = foot
			collider.shape = shape
			stone.add_child(collider)
		add_child(stone)
		add_to_group("world_obstacles")

	## Fecha à vista: a passagem barra na hora e as cordas se reatam em 0,8 s.
	func tie_shut() -> void:
		close()
		create_tween().tween_method(_tie, 0.0, 1.0, .8)

	func _tie(part: float) -> void:
		tied = part
		for child in get_children():
			if child is PortGate.GateSlice:
				child.queue_redraw()

	func _foot(u: float) -> Vector2:
		return end_a.lerp(end_b, u).round()

	func _base(u: float) -> PackedVector2Array:
		var at := _foot(u)
		return PackedVector2Array([at + Vector2(-7, -1), at + Vector2(0, -5), at + Vector2(7, -1), at + Vector2(0, 3)])

	func blocks_ground_point(point: Vector2, clearance := 0.0) -> bool:
		var local := to_local(point)
		for foot in POSTS.map(_base):
			if Geometry2D.is_point_in_polygon(local, foot):
				return true
			for edge in range(foot.size()):
				if local.distance_to(Geometry2D.get_closest_point_to_segment(local, foot[edge], foot[(edge + 1) % foot.size()])) < clearance:
					return true
		return false

	## Uma corda no ponto u da passagem, esticada de marco a marco; o peso do disco a cede no meio.
	func _rope(u: float, height: float) -> Vector2:
		var v := inverse_lerp(POSTS[0], POSTS[1], u)
		return end_a.lerp(end_b, u) + Vector2(0, SAG * sin(v * PI) - height)

	func draw_slice(slice: PortGate.GateSlice, step: int) -> void:
		for u: float in POSTS:
			if step == roundi(u * bars):
				_draw_post(slice, u)
		if opened:
			return
		var done := (POSTS[1] - POSTS[0]) * .5 * tied
		for span in [[POSTS[0], POSTS[0] + done], [POSTS[1] - done, POSTS[1]]]:
			var u0 := maxf(span[0], (step - .5) / bars)
			var u1 := minf(span[1], (step + .5) / bars)
			if u0 >= u1:
				continue
			for height: float in ROPES:
				var from := _rope(u0, height) - slice.position
				var to := _rope(u1, height) - slice.position
				slice.draw_line(from + Vector2(0, 1), to + Vector2(0, 1), Color(0, 0, 0, .45), 1)
				slice.draw_line(from, to, LINEN, 2)
		if plain or tied < 1.0:
			return
		# Cada fatia desenha só as suas colunas do disco: assim ele respeita quem passa ao lado.
		var art := _disc_art()
		var tall := art.get_height()
		var corner := _foot(.5) - Vector2(floori(art.get_width() * .5), DISC_UP + floori(tall * .5))
		var x0 := maxf(corner.x, roundf(end_a.lerp(end_b, (step - .5) / bars).x))
		var x1 := minf(corner.x + art.get_width(), roundf(end_a.lerp(end_b, (step + .5) / bars).x))
		if x0 < x1:
			slice.draw_texture_rect_region(art, Rect2(Vector2(x0, corner.y) - slice.position, Vector2(x1 - x0, tall)), Rect2(x0 - corner.x, 0, x1 - x0, tall))

	func _draw_post(slice: Node2D, u: float) -> void:
		var foot := _foot(u) - slice.position
		slice.draw_set_transform(foot + Vector2(0, 2), 0, Vector2(1, .5))
		slice.draw_circle(Vector2.ZERO, 11.0, Color(.01, .02, .04, .38))
		slice.draw_set_transform(Vector2.ZERO)
		if opened and not plain:
			# A metade do disco que caiu, deitada ao pé do marco.
			var half := _disc_art(-1 if u < .5 else 1)
			slice.draw_set_transform(foot + (Vector2(20, 5) if u < .5 else Vector2(-21, -4)), 0, Vector2(1, .5))
			slice.draw_texture(half, -(half.get_size() * .5).floor())
			slice.draw_set_transform(Vector2.ZERO)
		var art: Dictionary = Bairros3D.entry("mec_selo")
		if art.is_empty():
			slice.draw_rect(Rect2(foot + Vector2(-4, -46), Vector2(8, 46)), Color("8a8270"))
		else:
			for cut in POST_CUTS:
				slice.draw_texture_rect_region(art["texture"], Rect2(foot + cut[1], cut[0].size), cut[0])
		# A corda dá a volta no marco; cortada, só um palmo dela pende do nó.
		for height: float in ROPES:
			slice.draw_rect(Rect2(foot + Vector2(-4, -height - 1), Vector2(10, 3)), LINEN.darkened(.35))
			slice.draw_rect(Rect2(foot + Vector2(-4, -height - 1), Vector2(10, 1)), LINEN)
			if opened:
				var knot := foot + Vector2(5 if u < .5 else -4, -height + 1)
				slice.draw_line(knot, knot + Vector2(0, 7), LINEN.darkened(.25), 1)

	## O disco no plano da passagem (cada duas colunas descem um pixel), pintado pixel a pixel.
	## side: 0 inteiro; -1 e 1, as metades partidas.
	static func _disc_art(side := 0) -> ImageTexture:
		if _discs.has(side):
			return _discs[side]
		var drop := floori(DISC.x * .5)
		var image := Image.create(DISC.x * 2 + 1, (DISC.y + drop) * 2 + 1, false, Image.FORMAT_RGBA8)
		for x in range(-DISC.x, DISC.x + 1):
			for y in range(-DISC.y, DISC.y + 1):
				var far := Vector2(x / (DISC.x + .3), y / (DISC.y + .3)).length()
				var crack: int = [0, 1, 2, 1, 0, -1, -2, -1][posmod(y, 8)]
				if far > 1.0 or (x - crack) * side < 0:
					continue
				var tone := Color("8e3b2c")
				if far > .92:
					tone = Color("3a140e")
				elif far > .78:
					tone = Color("b4593f") if y < x else Color("6b291e")
				# Duas bocas: lábios claros, a fenda escura e dois pontos de linho.
				var along := absi(x) - 7
				if absi(along) <= 5 and absi(y) <= 3 and absi(along) + absi(y) <= 6:
					tone = Color("2b0d09") if y == 0 else Color("e0a07c")
				if absi(along) == 2 and absi(y) <= 3:
					tone = Color("4a1a12")
				if side != 0 and x == crack:
					tone = Color("3a140e")
				image.set_pixel(x + DISC.x, y + DISC.y + drop + floori(x * .5), tone)
		_discs[side] = ImageTexture.create_from_image(image)
		return _discs[side]


## Placa de pedra rente ao chão, desenhada abaixo dos atores. Acende enquanto tem peso.
## "drowned": a da ilha do afogado (alvo do Sheut); "was"/"would": as duas das Duas Vozes
## (só "would", a do nicho, é alvo; "was" só sente o peso).
class Plate extends Node2D:
	var piece := ""
	var game: Node
	var handler: Script
	## Resolvida: acesa para sempre (no Alagado, afundada sob a oferenda).
	var solved := false
	## Brilho curto quando a sombra pisa sem efeito.
	var flash := 0.0
	var lit := false
	## Em F: a placa S, para chamar quando só ela tem peso.
	var partner: Plate
	var _time := 0.0

	func _ready() -> void:
		z_index = -13
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if piece != "was":
			add_to_group(Sheut.TARGETS)

	func reach() -> float:
		return PLATE_REACH if piece == "drowned" else VOICE_REACH

	## Só a sombra em S, nada em F: F chama.
	func calling() -> bool:
		return piece == "was" and not solved and not lit and is_instance_valid(partner) and partner.lit

	func _process(delta: float) -> void:
		# Senu longe (o corpo; a sombra fica a 12 tiles dele): nada pesa nem se desenha.
		var near: bool = is_instance_valid(game.player) and game.player.global_position.distance_to(global_position) < 640.0
		if not near and not lit and flash <= 0.0:
			return
		_time += delta
		flash = maxf(0.0, flash - delta)
		var now: bool = game != null and Sheut.weighs(game, global_position, reach())
		if now != lit:
			lit = now
			if handler != null:
				handler.plate_weight(game, self, now)
		if near:
			queue_redraw()

	func sheut_kind() -> String:
		return "plate"

	func sheut_radius() -> float:
		return reach()

	func sheut_sound() -> String:
		return "water_plop" if piece == "drowned" else "parry"

	func promise_open(game) -> bool:
		return handler.plate_open(game, self)

	func promise_kept(game) -> bool:
		return handler.plate_kept(game, self)

	func promise_undo(game) -> void:
		handler.plate_undo(game, self)

	func _draw() -> void:
		# As das Vozes são lajes do tamanho de um tile, irmãs: mesma face, mesma boca.
		var voice := piece != "drowned"
		var half := Vector2(26, 13) if voice else Vector2(15, 7.5)
		var floor_quad := PackedVector2Array([Vector2(-half.x, 0), Vector2(0, -half.y), Vector2(half.x, 0), Vector2(0, half.y)])
		var sunk := piece == "drowned" and solved
		var lift := Vector2(0, 1) if sunk else Vector2(0, -3 if voice else -2)
		var face := PackedVector2Array()
		for corner in floor_quad:
			face.append(corner + lift)
		# Junta escura em volta, e as duas faces da frente.
		draw_colored_polygon(PackedVector2Array([floor_quad[0] + Vector2(-1, 0), floor_quad[1] + Vector2(0, -1), floor_quad[2] + Vector2(1, 0), floor_quad[3] + Vector2(0, 1)]), Color("191820"))
		if not sunk:
			draw_colored_polygon(PackedVector2Array([face[0], face[3], floor_quad[3], floor_quad[0]]), STONE.darkened(.35))
			draw_colored_polygon(PackedVector2Array([face[3], face[2], floor_quad[2], floor_quad[3]]), STONE.darkened(.5))
		var glow := 1.0 if solved and not sunk else (1.0 if lit else flash / .6)
		# Apagada, a placa respira devagar: chama o olho sem dizer o que fazer. Quando só a outra
		# tem peso, F respira depressa, em ouro: falta alguém aqui.
		var idle := 0.0 if solved or lit else .18 * maxf(0.0, sin(_time * 1.6))
		if calling():
			idle = .3 + .4 * (.5 + .5 * sin(_time * 6.0))
		var base := Color("a39a82") if piece != "drowned" else Color("7f8c88")
		draw_colored_polygon(face, base if not sunk else Color("2a3434"))
		var inner := PackedVector2Array()
		for corner in face:
			inner.append(lift + (corner - lift) * .72)
		inner.append(inner[0])
		draw_polyline(inner, Color("9c8452") if piece != "drowned" else base.darkened(.3), 1)
		var dark := Color("3b3346") if piece != "drowned" else VIOLET.darkened(.1)
		var ink := dark.lerp(Color("ffe7a8"), clampf(glow + idle, 0.0, 1.0))
		if glow > .05:
			draw_set_transform(lift, 0, Vector2(1, .5))
			draw_circle(Vector2.ZERO, half.x, Color(GOLD, .10 * glow))
			draw_set_transform(Vector2.ZERO)
		match piece:
			"drowned":
				if sunk:
					return
				# A água, como no hieróglifo n: três linhas quebradas.
				for row in [-2, 0, 2]:
					var points := PackedVector2Array()
					for step in range(6):
						points.append(Vector2(-6 + step * 2.4, lift.y + row + (-1 if step % 2 == 0 else 0)).round())
					draw_polyline(points, ink, 1)
			"was", "would":
				# A boca (hieróglifo r), a mesma das metades do desenho, com um traço atrás (o que
				# foi) ou à frente (o que seria).
				var mouth := PackedVector2Array([Vector2(-9, 0), Vector2(-4, -4), Vector2(4, -4), Vector2(9, 0), Vector2(4, 4), Vector2(-4, 4), Vector2(-9, 0)])
				for index in range(mouth.size()):
					mouth[index] += lift
				draw_polyline(mouth, ink, 2)
				draw_line(lift + Vector2(-5, 0), lift + Vector2(5, 0), ink, 1)
				var side := -1.0 if piece == "was" else 1.0
				draw_line(lift + Vector2(side * 14, -3), lift + Vector2(side * 14, 3), ink, 2)


## O degrau do afogado: pedra afundada na fossa, ao sul da ilha, até a sombra pisar a placa;
## então sobe e fica. A fossa continua funda no plano: a pedra só desliga os dois trechos da
## beira (grupo `crypt_brinks`, catacombs_ground.gd) entre a água rasa, ela e a ilha.
class Step extends Node2D:
	var game: Node
	var risen := 0.0
	var up := false
	var _tween: Tween

	func _ready() -> void:
		z_index = -13
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	## Os trechos de beira ao norte e ao sul do degrau (o chão os refaz ao abrir o Nicho Velado).
	func edges() -> Array:
		var found: Array = []
		var ground: Variant = game.get_meta("catacombs_ground", null)
		if not is_instance_valid(ground) or ground.get_node_or_null("Brink") == null:
			return found
		var tile := Layout.unproject(global_position)
		var marks := [Layout.iso(tile + Vector2(0, -.5)), Layout.iso(tile + Vector2(0, .5))]
		for child in ground.get_node("Brink").get_children():
			if child is CollisionShape2D and child.shape is SegmentShape2D:
				var middle: Vector2 = ground.to_global((child.shape.a + child.shape.b) * .5)
				for mark: Vector2 in marks:
					if middle.distance_to(mark) < 2.0:
						found.append(child)
		return found

	func apply_edges() -> void:
		for edge in edges():
			edge.set_deferred("disabled", up)

	func set_risen(value: bool, animate: bool) -> void:
		up = value
		if _tween != null and _tween.is_valid():
			_tween.kill()
		apply_edges()
		if not animate or not is_inside_tree():
			risen = 1.0 if value else 0.0
			queue_redraw()
			return
		_tween = create_tween()
		_tween.tween_method(func(level: float):
			risen = level
			queue_redraw(), risen, 1.0 if value else 0.0, .4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var foot := PackedVector2Array([Vector2(-16, 0), Vector2(0, -8), Vector2(16, 0), Vector2(0, 8)])
		var height := 4.0 * risen
		# Afundada, a pedra fica no fundo da fossa, apagada: dá para adivinhar que está lá.
		var lift := Vector2(0, -height + (1.0 - risen) * 6.0)
		var top := PackedVector2Array()
		for corner in foot:
			top.append(corner * .84 + lift)
		var tone := Color("8a948f")
		var alpha := .38 + .62 * risen
		var low := Vector2(0, height + 2)
		if risen > .02:
			draw_colored_polygon(PackedVector2Array([top[0], top[3], top[3] + low, top[0] + low]), Color(tone.darkened(.35), alpha))
			draw_colored_polygon(PackedVector2Array([top[3], top[2], top[2] + low, top[3] + low]), Color(tone.darkened(.5), alpha))
		draw_colored_polygon(top, Color(tone, alpha))
		var rim := top.duplicate()
		rim.append(top[0])
		draw_polyline(rim, Color(Color("14131a"), alpha), 1)
		if risen > .02:
			# Espuma onde a pedra rompe a água.
			draw_line(top[0] + low, top[3] + low, Color(.75, .9, .9, .6 * risen), 1)
			draw_line(top[3] + low, top[2] + low, Color(.75, .9, .9, .6 * risen), 1)


## O desenho do chão das Duas Vozes em duas metades: a oeste acende com peso no que foi, a leste
## com peso no que seria. Aberto, o centro brilha e um traço aponta o nicho.
class VoicesFloor extends Node2D:
	var game: Node
	var was: Plate
	var would: Plate
	var open := false
	var solved := false
	var niche := Vector2.ZERO
	## Os sulcos, já em pixels locais e um ponto por pixel: de F à metade oeste, de S à leste.
	var groove_was := PackedVector2Array()
	var groove_would := PackedVector2Array()
	var _time := 0.0

	func _ready() -> void:
		z_index = -13
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		groove_was = _trace(Plan.PUZZLE["groove_was"])
		groove_would = _trace(Plan.PUZZLE["groove_would"])

	func _trace(tiles: Array) -> PackedVector2Array:
		var dots := PackedVector2Array()
		for index in range(tiles.size() - 1):
			var a: Vector2 = Layout.iso(Plan.at(tiles[index])) - position
			var b: Vector2 = Layout.iso(Plan.at(tiles[index + 1])) - position
			var count := maxi(1, int(a.distance_to(b)))
			for step in range(count):
				var dot := a.lerp(b, float(step) / count).floor()
				if dots.is_empty() or dots[dots.size() - 1] != dot:
					dots.append(dot)
		return dots

	## Sulco raso na pedra (escuro, com a borda de baixo clara). `glow` o enche de ouro; `run` > 0
	## manda uma luz correndo da placa para o desenho, < 0 do desenho para a placa (chamando).
	func _groove(dots: PackedVector2Array, glow: float, run: float) -> void:
		var count := dots.size()
		for dot in dots:
			draw_rect(Rect2(dot + Vector2(0, 2), Vector2(2, 1)), Color("c9bfa3", .3))
			draw_rect(Rect2(dot, Vector2(2, 2)), Color("221f22", .6))
		for dot in dots:
			draw_rect(Rect2(dot + Vector2(0, 1), Vector2(2, 1)), Color("3a3532", .8))
		if glow > .02:
			for dot in dots:
				draw_rect(Rect2(dot + Vector2(0, 1), Vector2(2, 1)), Color(Color("ffe7a8"), .85 * glow))
		if absf(run) > .02:
			var head := fposmod(_time * .9, 1.0)
			if run < 0.0:
				head = 1.0 - head
			for index in range(count):
				var gap := absf(float(index) / count - head)
				if gap < .08:
					draw_rect(Rect2(dots[index] + Vector2(0, -1), Vector2(2, 2)), Color(Color("fff0c4"), absf(run) * (1.0 - gap / .08)))

	func _process(delta: float) -> void:
		_time += delta
		if is_instance_valid(game.player) and game.player.global_position.distance_to(global_position) < 640.0:
			queue_redraw()

	func _half(side: float, glow: float) -> void:
		var ink := Color("b3a98e").lerp(Color("ffe7a8"), glow)
		var from := PI * .5 if side < 0.0 else -PI * .5
		var shift := Vector2(side * 4, 0)
		draw_set_transform(shift, 0, Vector2(1, .5))
		if glow > .05:
			draw_arc(Vector2.ZERO, 69.0, from, from + PI, 28, Color(GOLD, .28 * glow), 12.0)
		for radius in [76.0, 62.0]:
			draw_arc(Vector2.ZERO, radius, from, from + PI, 28, Color(ink, .85 + .15 * glow), 2.0)
		draw_set_transform(Vector2.ZERO)
		for tick in range(5):
			var angle := from + PI * (tick + .5) / 5.0
			var a := Vector2(cos(angle), sin(angle) * .5)
			draw_line(a * 50.0 + shift, a * 58.0 + shift, Color(ink, .8), 1.0)
		# A boca de cada metade olha para o centro.
		var mouth := Vector2(side * 36, 0)
		var lens := PackedVector2Array([mouth + Vector2(-9, 0), mouth + Vector2(-4, -4), mouth + Vector2(4, -4), mouth + Vector2(9, 0), mouth + Vector2(4, 4), mouth + Vector2(-4, 4), mouth + Vector2(-9, 0)])
		draw_polyline(lens, Color(ink, .7 + .3 * glow), 2.0)
		draw_line(mouth + Vector2(-5, 0), mouth + Vector2(5, 0), Color(ink, .7 + .3 * glow), 1.0)

	func _draw() -> void:
		var west := 1.0 if (open or solved or (is_instance_valid(was) and was.lit)) else 0.0
		var east := 1.0 if (open or solved or (is_instance_valid(would) and would.lit)) else 0.0
		if east < 1.0 and is_instance_valid(would):
			east = would.flash / .6
		# Só a metade leste com peso: a oeste chama, piscando, e a luz corre do desenho até F.
		var call: bool = is_instance_valid(was) and was.calling()
		if call:
			west = .1 + .7 * (.5 + .5 * sin(_time * 6.0))
		_groove(groove_was, west if not call else 0.0, -1.0 if call else (.8 if west >= 1.0 and not solved else 0.0))
		# Aberto, a luz do sulco de S corre para o nicho: por onde o corpo tem de ir.
		_groove(groove_would, east, -1.0 if open and not solved else (.8 if east >= 1.0 and not solved else 0.0))
		_half(-1.0, west)
		_half(1.0, east)
		draw_line(Vector2(0, -36), Vector2(0, 36), Color(Color("6d6658"), .5), 1.0)
		if not (open or solved):
			return
		var pulse := .7 + .3 * sin(_time * 3.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
		draw_circle(Vector2.ZERO, 22.0, Color(Color("fff0c4"), .18 * pulse))
		draw_arc(Vector2.ZERO, 22.0, 0, TAU, 24, Color(GOLD, .8 * pulse), 2.0)
		draw_set_transform(Vector2.ZERO)


## A cabeça A sussurra quando a sombra pisa S sozinha: três sílabas baixas e um fio de pó dourado
## que sai da boca e vai pousar em F.
class Whisper extends Node2D:
	const SECONDS := 2.2
	var to := Vector2.ZERO
	var _time := 0.0

	func _ready() -> void:
		z_index = 3
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var voice := AudioStreamPlayer2D.new()
		voice.bus = "Vozes"
		voice.volume_db = -9.0
		voice.pitch_scale = .58
		voice.max_distance = 1100.0
		voice.attenuation = 1.2
		add_child(voice)
		var tween := create_tween()
		for syllable in WHISPER:
			tween.tween_callback(func():
				voice.stream = syllable
				voice.play())
			tween.tween_interval(.24)

	func _process(delta: float) -> void:
		_time += delta
		if _time >= SECONDS:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var mouth := Vector2(0, -24)
		for index in range(7):
			var t := clampf((_time - index * .12) / 1.5, 0.0, 1.0)
			if t <= 0.0 or t >= 1.0:
				continue
			var at := mouth.lerp(to, t) + Vector2(sin(t * 9.0 + index) * 3.0, -10.0 * sin(t * PI))
			draw_rect(Rect2(at.floor(), Vector2(2, 2) if index % 3 == 0 else Vector2.ONE), Color(Color("ffe7a8"), .8 * sin(t * PI)))


## Nível Alagado, antes da pedra subir: uma sombra sem corpo desce à água rasa, cruza a funda
## até a ilha, a placa acende sob ela e ela some. Diz sem texto que a sombra anda sobre a água.
class Passer extends Node2D:
	const NEAR_TILES := 5.5
	const AGAIN_SECONDS := 25.0
	var game: Node
	var plate: Plate
	var _wait := 0.0
	var _armed := true
	var _figure: Node2D
	var _rings: Array = []
	var _last_ring := 0.0

	func _ready() -> void:
		z_index = -12
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_wait = maxf(0.0, _wait - delta)
		# Só redesenha com anel na água (inclui o quadro que apaga o último).
		if not _rings.is_empty():
			for ring in _rings:
				ring[1] += delta
			_rings = _rings.filter(func(ring): return ring[1] < 1.1)
			queue_redraw()
		if is_instance_valid(_figure) or plate.solved or not is_instance_valid(game.player):
			return
		var tiles := (Layout.unproject(game.player.global_position) - Layout.unproject(plate.global_position)).length()
		# Volta a valer depois que Senu se afasta: uma vez por chegada, no máximo a cada 25 s.
		if tiles > NEAR_TILES + 3.0:
			_armed = true
		var sheut: Node = Sheut.of(game)
		if _armed and _wait <= 0.0 and tiles <= NEAR_TILES and sheut != null and sheut.state == Sheut.State.IDLE and not game.respawning:
			_armed = false
			_wait = AGAIN_SECONDS
			_walk(sheut)

	func _walk(sheut: Node) -> void:
		if sheut == null:
			return
		var path: Array = []
		for tile in Plan.PUZZLE["drowned_passer"]:
			path.append(Layout.iso(Plan.at(tile)))
		_last_ring = 0.0
		var shade := Sheut.ShadowBody.new()
		shade.sheut = sheut
		shade.position = path[0]
		shade.heading = (path[1] - path[0]).normalized()
		shade.fade = 0.0
		game.actors.add_child(shade)
		shade.collision_mask = 0
		shade.get_node("Pes").set_deferred("disabled", true)
		_figure = shade
		var tween := shade.create_tween()
		tween.tween_method(func(level: float):
			shade.fade = level
			shade.get_node("Figura").queue_redraw(), 0.0, .8, .5)
		for leg in range(1, path.size()):
			var from: Vector2 = path[leg - 1]
			var to: Vector2 = path[leg]
			tween.tween_callback(func(): shade.heading = (to - from).normalized())
			tween.tween_method(func(t: float):
				var before: Vector2 = shade.global_position
				shade.global_position = from.lerp(to, t)
				shade.distance += before.distance_to(shade.global_position)
				shade.speed = 40.0
				if shade.distance - _last_ring >= 14.0:
					_last_ring = shade.distance
					_rings.append([shade.global_position - global_position, 0.0])
				shade.get_node("Figura").queue_redraw(), 0.0, 1.0, from.distance_to(to) / 34.0)
		tween.tween_callback(func():
			shade.speed = 0.0
			plate.flash = .6
			Sfx.play(plate, "water_plop", plate.global_position, -8.0, .8)
			shade.get_node("Figura").queue_redraw())
		tween.tween_interval(.7)
		tween.tween_method(func(level: float):
			shade.fade = level
			shade.get_node("Figura").queue_redraw(), .8, 0.0, .6)
		tween.tween_callback(shade.queue_free)

	func _draw() -> void:
		# Anéis onde os pés tocam a água funda.
		for ring in _rings:
			var t: float = ring[1] / 1.1
			draw_set_transform(ring[0], 0, Vector2(1, .5))
			draw_arc(Vector2.ZERO, 3.0 + 9.0 * t, 0, TAU, 16, Color(.75, .9, .95, .55 * (1.0 - t)), 1.0)
			draw_set_transform(Vector2.ZERO)


## O clarão da lâmpada atrás do pedestal durante o rito.
class Flare extends Node2D:
	var _time := 0.0

	func _ready() -> void:
		z_index = 3
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var power := clampf(_time / .4, 0.0, 1.0) * clampf((RITE_SECONDS - _time) / .5, 0.0, 1.0)
		for k in 6:
			draw_circle(Vector2.ZERO, 34.0 * (1.0 - k / 6.0), Color(1.0, .62, .25, (.05 + .025 * k) * power))


## Depois do texto do pedestal: a lâmpada acende, a sombra vai até a pintura e volta, a alma entra.
class Rite extends Node:
	var game: Node
	var _started := false
	var _figure
	var _flare: Node2D

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_PAUSABLE

	func _process(_delta: float) -> void:
		if _started or game.hud.overlay != "" or game.respawning or game.player.dead:
			return
		_started = true
		_play()

	func _play() -> void:
		var player: SenuPlayer = game.player
		player.cancel_actions()
		player.controls_enabled = false
		player.velocity = Vector2.ZERO
		player.play_gesture("meditar", RITE_SECONDS)
		Sheut._sound(player, "power_shadow")
		_flare = Flare.new()
		_flare.position = Layout.iso(Plan.at(Vector2(36.0, 4.0))) + Vector2(0, -26)
		game.world_stage.add_child(_flare)
		var sheut: Node = Sheut.of(game)
		var from := player.global_position
		var to := Layout.iso(Plan.at(Plan.PUZZLE["rite_stop"]))
		if sheut != null:
			var shade := Sheut.ShadowBody.new()
			shade.sheut = sheut
			shade.position = from
			shade.heading = (to - from).normalized()
			game.actors.add_child(shade)
			shade.collision_mask = 0
			_figure = shade
		var tween := create_tween()
		tween.tween_interval(.25)
		tween.tween_method(func(t: float):
			if is_instance_valid(_figure):
				var before: Vector2 = _figure.global_position
				_figure.global_position = from.lerp(to, t)
				_figure.distance += before.distance_to(_figure.global_position)
				_figure.speed = 60.0 if t < 1.0 else 0.0
				_figure.get_node("Figura").queue_redraw(), 0.0, 1.0, .9)
		tween.tween_callback(func():
			if is_instance_valid(_figure):
				_figure.speed = 0.0
				_figure.get_node("Figura").queue_redraw())
		tween.tween_interval(.75)
		tween.tween_callback(func():
			if is_instance_valid(_figure):
				_figure.fly_home(game.player))
		tween.tween_interval(RITE_SECONDS - .25 - .9 - .75)
		tween.tween_callback(_finish)

	func _finish() -> void:
		if is_instance_valid(_flare):
			_flare.queue_free()
		if is_instance_valid(game.player) and not game.house_busy and not game.opening_active:
			game.player.controls_enabled = true
			if game.player.gesture == "meditar":
				game.player.gesture = ""
		Sheut.grant(game)
		game.remove_meta("sheut_rite")
		queue_free()


# ---------------------------------------------------------------- montagem

## Catacombs.build chama isto depois do atalho e antes dos inimigos.
static func build(game) -> void:
	var handler: Script = load(SCRIPT_PATH)
	migrate(game.store.data)
	var p := {}
	# (a) Câmara da Sombra.
	p["shadow_gate"] = _gate(game, ShadeGate.new(), "GradeDaSombra", Plan.PUZZLE["shadow_grate"])
	p["shadow_lever"] = _fixture(game, handler, Plan.ID_SHADOW_GRATE, "shadow_lever", Plan.PUZZLE["shadow_lever"])
	p["shadow_read"] = _fixture(game, handler, "cata_grade_sombra_ler", "shadow_read", Plan.PUZZLE["shadow_read"])
	# (b) Nível Alagado.
	var step := Step.new()
	step.game = game
	step.name = "DegrauDoAfogado"
	step.position = Layout.iso(Plan.at(Vector2(Plan.PUZZLE["drowned_step"])))
	game.world_stage.add_child(step)
	p["drowned_step"] = step
	p["drowned_plate"] = _plate(game, handler, "drowned", Plan.PUZZLE["drowned_plate"])
	p["offering"] = _fixture(game, handler, Plan.ID_OFFERING, "offering", Plan.PUZZLE["drowned_plate"])
	var passer := Passer.new()
	passer.name = "SombraQuePassa"
	passer.game = game
	passer.plate = p["drowned_plate"]
	game.world_stage.add_child(passer)
	p["drowned_passer"] = passer
	# (c) Duas Vozes e o lacre da Tumba.
	p["voice_was"] = _plate(game, handler, "was", Plan.PUZZLE["voice_was"])
	p["voice_would"] = _plate(game, handler, "would", Plan.PUZZLE["voice_would"])
	p["voice_was"].partner = p["voice_would"]
	p["niche_gate"] = _gate(game, ShadeGate.new(), "GradeDoNicho", Plan.PUZZLE["niche_grate"])
	var drawing := VoicesFloor.new()
	drawing.name = "DesenhoDasVozes"
	drawing.game = game
	drawing.was = p["voice_was"]
	drawing.would = p["voice_would"]
	drawing.position = Layout.iso(Plan.at(Plan.PUZZLE["voices_floor"]))
	drawing.niche = Layout.iso(Plan.at(Plan.PUZZLE["voice_would"]))
	game.world_stage.add_child(drawing)
	p["voices_floor"] = drawing
	p["tomb_seal"] = _gate(game, TombSeal.new(), "LacreDaTumba", Plan.PUZZLE["tomb_seal"])
	var west := TombSeal.new()
	west.plain = true
	west.opened = true
	p["tomb_west"] = _gate(game, west, "CordaDasInscricoes", load("res://scripts/world/sisters_encounter.gd").WEST_ROPE)
	p["tomb_read"] = _fixture(game, handler, "cata_lacre_ler", "tomb_read", Plan.PUZZLE["tomb_read"])
	game.set_meta("catacombs_puzzles", p)
	# A grade do atalho: a sombra vinda da Rotunda passa por ela e puxa a alavanca da Capela.
	var shortcut: Variant = game.get_meta("catacombs_gate", null)
	if is_instance_valid(shortcut):
		shortcut.add_to_group(Sheut.BARS)
	sync(game)


## Saves de antes do lacre (memória; vai ao disco na próxima torre, como a chave-lança).
static func migrate(data: Dictionary) -> void:
	var collected: Array = data["collected"]
	if Plan.ID_E2 in collected:
		return
	collected.append(Plan.ID_E2)
	if (Plan.ID_SHORTCUT in collected or str(data.get("checkpoint", "")) == "lament_rest") and not Plan.ID_TUMB_FREE in collected:
		collected.append(Plan.ID_TUMB_FREE)


static func _gate(game, gate: PortGate, label: String, ends: Array) -> PortGate:
	var a := Layout.iso(Plan.at(ends[0]))
	var b := Layout.iso(Plan.at(ends[1]))
	gate.name = label
	gate.gate_id = "aqueduct"
	gate.position = (a + b) * .5
	gate.end_a = a - gate.position
	gate.end_b = b - gate.position
	if gate is ShadeGate:
		gate.game = game
	game.actors.add_child(gate)
	return gate


static func _fixture(game, handler: Script, id: String, piece: String, tile: Vector2) -> Fixture:
	var item := Fixture.new()
	item.item_id = id
	item.piece = piece
	item.handler = handler
	item.label = Plan.PUZZLE_LABELS.get(piece, "")
	item.position = Layout.iso(Plan.at(tile))
	game.actors.add_child(item)
	return item


static func _plate(game, handler: Script, piece: String, tile: Vector2) -> Plate:
	var plate := Plate.new()
	plate.name = "Placa_" + piece
	plate.piece = piece
	plate.game = game
	plate.handler = handler
	plate.position = Layout.iso(Plan.at(tile))
	game.world_stage.add_child(plate)
	return plate


## O chão foi refeito (Catacombs.open_veil): a pedra que já subiu volta a desligar a beira.
static func refresh_ground(game) -> void:
	var step: Variant = parts(game).get("drowned_step")
	if is_instance_valid(step):
		step.apply_edges()


static func parts(game) -> Dictionary:
	return game.get_meta("catacombs_puzzles", {})


static func _has(game, id: String) -> bool:
	return id in game.store.data["collected"]


## Põe cada peça no estado que `collected` manda (na montagem e nos testes).
static func sync(game) -> void:
	var p := parts(game)
	if p.is_empty():
		return
	var grate := _has(game, Plan.ID_SHADOW_GRATE)
	p["shadow_gate"].set_open(grate)
	var lever: Fixture = p["shadow_lever"]
	lever.opened = grate
	lever.active = not grate
	lever.promised = false
	p["shadow_read"].active = not grate
	var bridge := _has(game, Plan.ID_DROWNED)
	p["drowned_step"].set_risen(bridge, false)
	p["drowned_plate"].solved = bridge
	var offering: Fixture = p["offering"]
	offering.opened = _has(game, Plan.ID_OFFERING)
	offering.active = bridge and not offering.opened
	offering.visible = bridge
	var voices := _has(game, Plan.ID_VOICES)
	p["niche_gate"].set_open(voices)
	for piece in ["voice_was", "voice_would", "voices_floor"]:
		p[piece].solved = voices
	p["voices_floor"].open = false
	var tomb := Plan.tomb_open(game.store.data["collected"], game.store.data["defeated"])
	p["tomb_seal"].set_open(tomb)
	p["tomb_west"].set_open(true)
	p["tomb_read"].active = not tomb
	var shortcut: Variant = game.get_meta("catacombs_gate", null)
	if is_instance_valid(shortcut):
		var open := _has(game, Plan.ID_SHORTCUT)
		shortcut.set_open(open)
		for item in game.get_tree().get_nodes_in_group("interactables"):
			if item.get("piece") == "lever" and item.item_id == Plan.ID_SHORTCUT:
				item.opened = open
				item.active = not open
			elif item.get("piece") == "grate":
				item.active = not open


# ---------------------------------------------------------------- interação

## Peças próprias (Fixture.extra_activate).
static func activate(game, item) -> bool:
	match item.piece:
		"shadow_lever":
			if not game.store.collect(Plan.ID_SHADOW_GRATE, 0):
				return false
			item.opened = true
			item.active = false
			item.promised = false
			item.queue_redraw()
			parts(game)["shadow_gate"].open()
			parts(game)["shadow_read"].active = false
			_sound(item, "door_open")
			if not Sheut.promising(game):
				game.hud.toast("A grade da Câmara cedeu", GOLD, 3.5)
			return true
		"shadow_read":
			var text: Array = Plan.PUZZLE_TEXTS["shadow_grate_sheut" if Souls.has(game.store.data, Sheut.ID) else "shadow_grate"]
			game.hud.show_dialog(text[0], text[1])
			return true
		"offering":
			if not game.store.collect(Plan.ID_OFFERING, 0):
				return false
			item.opened = true
			item.active = false
			for piece in Economy.coin_pieces(OFFERING_COINS):
				game._spawn_loot("coin", piece, item.position)
			for piece in Economy.xp_pieces(OFFERING_XP):
				game._spawn_loot("xp", piece, item.position)
			var text: Array = Plan.PUZZLE_TEXTS["offering"]
			game.hud.show_dialog(text[0], text[1])
			return true
		"tomb_read":
			var seal: Array = Plan.PUZZLE_TEXTS["tomb_seal"]
			game.hud.show_dialog(seal[0], seal[1])
			return true
	return false


## Leituras de catacombs.gd que mudam com os enigmas: o pedestal e as duas bocas.
## true se tratou; false deixa o texto de sempre.
static func reads(game, item) -> bool:
	match item.piece:
		"shadow":
			if Souls.has(game.store.data, Sheut.ID):
				var after: Array = Plan.PUZZLE_TEXTS["pedestal_after"]
				game.hud.show_dialog(after[0], after[1])
				return true
			game.hud.show_dialog(Plan.TEXTS["shadow"][0], Plan.TEXTS["shadow"][1])
			if not game.has_meta("sheut_rite"):
				var rite := Rite.new()
				rite.game = game
				rite.name = "RitoDaSombra"
				game.set_meta("sheut_rite", rite)
				game.add_child(rite)
			return true
		"voices":
			if _has(game, Plan.ID_VOICES):
				var open: Array = Plan.PUZZLE_TEXTS["voices_open"]
				game.hud.show_dialog(open[0], open[1])
				return true
	return false


# ---------------------------------------------------------------- (a) as alavancas

## A sombra puxou a alavanca da Câmara: a grade abre, sem gravar.
static func lever_open(game, lever: Fixture) -> bool:
	var gate: PortGate = parts(game)["shadow_gate"]
	if gate.opened or _has(game, Plan.ID_SHADOW_GRATE):
		return false
	gate.open()
	lever.promised = true
	lever.queue_redraw()
	parts(game)["shadow_read"].active = false
	return true


static func lever_undo(game, lever: Fixture) -> void:
	lever.promised = false
	if not _has(game, Plan.ID_SHADOW_GRATE):
		parts(game)["shadow_gate"].close()
		parts(game)["shadow_read"].active = true


## O mesmo contrato para a alavanca do atalho (CryptFixture de catacombs.gd).
static func shortcut_open(game) -> bool:
	var gate: Variant = game.get_meta("catacombs_gate", null)
	if not is_instance_valid(gate) or gate.opened or _has(game, Plan.ID_SHORTCUT):
		return false
	gate.open()
	return true


static func shortcut_undo(game) -> void:
	var gate: Variant = game.get_meta("catacombs_gate", null)
	if is_instance_valid(gate) and not _has(game, Plan.ID_SHORTCUT):
		gate.close()


# ---------------------------------------------------------------- (b) e (c): as placas

static func plate_open(game, plate: Plate) -> bool:
	var p := parts(game)
	if plate.solved:
		return false
	match plate.piece:
		"drowned":
			p["drowned_step"].set_risen(true, true)
			return true
		"would":
			plate.flash = .6
			if not p["voice_was"].lit:
				var tries: int = int(game.get_meta("voices_tries", 0)) + 1
				game.set_meta("voices_tries", tries)
				game.hud.toast("A segunda boca murmura sozinha. Ninguém a entende.", NOTE, 2.5)
				_whisper(game)
				if tries == HINT_AFTER:
					game.get_tree().create_timer(2.6).timeout.connect(_hint.bind(game))
				return false
			p["niche_gate"].open()
			p["voices_floor"].open = true
			game.hud.toast("As duas bocas falam juntas.", GOLD, 4.0)
			return true
	return false


static func _hint(game) -> void:
	if is_instance_valid(game) and game.hud != null:
		game.hud.toast(Plan.PUZZLE_TEXTS["voices_hint"], NOTE, 5.0)


## A cabeça A responde à sombra em S: sussurra, e o pó da boca vai pousar em F.
static func _whisper(game) -> void:
	var voice := Whisper.new()
	voice.name = "SussurroDaCabecaA"
	voice.position = Layout.iso(Plan.at(Plan.PUZZLE["voices_head_a"]))
	voice.to = Layout.iso(Plan.at(Plan.PUZZLE["voice_was"])) - voice.position
	game.world_stage.add_child(voice)
	game.set_meta("voices_whisper", voice)


static func _lacre_news(game) -> void:
	if is_instance_valid(game) and game.hud != null:
		game.hud.toast("Ao longe, um lacre se rompe", GOLD, 5.0)


static func plate_kept(game, plate: Plate) -> bool:
	if not Sheut.weighs(game, plate.global_position, plate.reach()):
		return false
	var p := parts(game)
	match plate.piece:
		"drowned":
			if not game.store.collect(Plan.ID_DROWNED, 0):
				return false
			plate.solved = true
			p["offering"].visible = true
			p["offering"].active = true
			_sound(plate, "water_plop")
			game.hud.toast("A laje afunda sob o peso de Senu", NOTE, 3.0)
			return true
		"would":
			if not game.store.collect(Plan.ID_VOICES, 0):
				return false
			for piece in ["voice_was", "voice_would", "voices_floor"]:
				p[piece].solved = true
			p["voices_floor"].open = false
			p["tomb_seal"].open()
			p["tomb_read"].active = false
			game.collect_loot("xp", VOICES_XP)
			game.get_tree().create_timer(1.2).timeout.connect(_lacre_news.bind(game))
			return true
	return false


static func plate_undo(game, plate: Plate) -> void:
	var p := parts(game)
	match plate.piece:
		"drowned":
			if not _has(game, Plan.ID_DROWNED):
				p["drowned_step"].set_risen(false, true)
		"would":
			if not _has(game, Plan.ID_VOICES):
				p["niche_gate"].close()
				p["voices_floor"].open = false


## Peso que entra na placa do que foi: o clique da pedra.
static func plate_weight(_game, plate: Plate, on: bool) -> void:
	if on and plate.piece == "was" and not plate.solved:
		_sound(plate, "parry", .7)


# ---------------------------------------------------------------- sombra da morte

## Recarregar sem ter meditado pode deixar a sombra atrás de uma peça que voltou a fechar:
## na ilha antes da pedra subir, no nicho antes das vozes, na Tumba ainda lacrada.
## Só a figura muda de lugar, como em Catacombs._free_shade.
static func free_shade(game) -> void:
	var shade: Node2D = DeathShade.node(game)
	if shade == null:
		return
	var at := where_shade_waits(game.store.data["collected"], Layout.unproject(shade.position) - Vector2(Plan.ORIGIN), game.store.data["defeated"])
	if at != Vector2.INF:
		shade.position = Layout.iso(Plan.at(at))


## Para onde a sombra vai (coordenadas locais), ou INF se ela pode ficar onde está.
static func where_shade_waits(collected: Array, local: Vector2, defeated := []) -> Vector2:
	var tile := Vector2i(local.round())
	if not Plan.ID_DROWNED in collected and tile in [Vector2i(17, 19), Plan.PUZZLE["drowned_step"]]:
		return Plan.PUZZLE["drowned_ashore"]
	if not Plan.ID_VOICES in collected and Rect2i(42, 15, 3, 2).has_point(tile):
		return Plan.PUZZLE["niche_ashore"]
	if not Plan.tomb_open(collected, defeated) and local.y > Plan.PUZZLE["tomb_seal"][0].y and Plan.room_at(Plan.at(local)) == "cata_tumba":
		return Plan.PUZZLE["tomb_ashore"]
	return Vector2.INF


static func _sound(at: Node2D, bank: String, pitch := 1.0) -> void:
	if Sfx.has_bank(bank) and is_instance_valid(at):
		Sfx.play(at, bank, at.global_position, 0.0, pitch)
