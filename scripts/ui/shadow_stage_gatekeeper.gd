extends "res://scripts/ui/shadow_stage.gd"
## Lugares do teatro de sombras para o Porteiro Sem Nome e o limiar das Catacumbas.
## O palco da abertura cuida da luz, da câmera e dos bonecos; aqui ficam só os cenários e as
## marcações novas. `cue` diz o que cada passo da cena pede (gatekeeper_shadow.gd).

const FLOOR := 277.0
const DOOR := 408.0
const KEEPER_SPOT := 396.0
const PALETTES := {
	"guarita": ["f8e2be", "d79a70", "8a4640", "38202a", "100b11", "5f363b", "43262d", "09070a", "211820", "d79a70"],
	"brasa": ["fff0c4", "f0a85e", "b0452f", "451a20", "130a0f", "7a3430", "52252a", "090609", "2a1319", "f0a85e"],
	"eco": ["f6e6b8", "c99f62", "566055", "182b2f", "070d11", "2c4446", "1e3336", "04080a", "10191b", "c99f62"],
	"irmas": ["dcebd8", "8fb5ac", "3d6468", "162a33", "060c11", "28474d", "1b353b", "04080a", "10191b", "8fb5ac"],
}

var cue := ""
var _gate_up := 0.0
var _past: Array = []

func _ready() -> void:
	voices = {"senu": "SENU", "porteiro": "PORTEIRO", "sombra": "ECO"}
	lively = ["guarita"]
	super()

func open_scene(which: String) -> void:
	_past.clear()
	super(which)

## Chamado ao abrir o lugar, antes do primeiro quadro, e a cada passo.
func set_cue(which: String) -> void:
	cue = which
	beat = 0.0

func setup_cast() -> void:
	match scene:
		"guarita":
			var keeper = _add("porteiro", "porteiro", Vector2(KEEPER_SPOT, FLOOR), -1, .6)
			keeper.held = "chave"
			keeper.pace = 3.0
			_add("senu", "senu", Vector2(168, FLOOR), 1, .4)
			if cue == "entra": cast["senu"].at.x = -30
			heart = Vector2(DOOR, 168)
		"placas": heart = Vector2(330, 130)
		"chegadas":
			_add("porteiro", "porteiro_jovem", Vector2(196, FLOOR), 1, .47).held = "chave"
			var people := [["homem", 300, "caixa_ombro"], ["mulher", 356, "jarro_cabeca"], ["homem", 414, ""], ["mulher", 466, "cesto"], ["homem", 528, "caixa_ombro"], ["homem", 590, ""]]
			for index in range(people.size()):
				_add("gente%d" % index, people[index][0], Vector2(people[index][1], FLOOR), -1, .4 + .02 * (index % 3)).burden = people[index][2]
			heart = Vector2(400, 190)
		"filha":
			var father = _add("porteiro", "porteiro_jovem", Vector2(246, FLOOR), 1, .52)
			father.held = "placa"
			father.crouch = 1.0
			father.to_crouch = 1.0
			_add("filha", "mulher", Vector2(364, FLOOR), -1, .3)
			heart = Vector2(330, 150)
		"no_placa": heart = Vector2(320, 150)
		"descida":
			_add("senu", "senu", Vector2(150, 96), 1, .3).held = "tocha"
			heart = Vector2(180, 60)
		"eco":
			_add("senu", "senu", Vector2(196, FLOOR), 1, .36).held = "tocha"
			_add("sombra", "senu", Vector2(424, 306), 1, .92)
			_add("irma_a", "irma", Vector2(404, 306), 1, .88)
			_add("irma_b", "irma", Vector2(444, 306), -1, .88)
			heart = Vector2(236, 190)
		"mao": heart = Vector2(300, 170)
	for puppet in cast.values(): puppet.settle()
	tick(0.0)

func tick(delta: float) -> void:
	if not cast.is_empty() or scene in ["placas", "no_placa", "mao"]:
		match scene:
			"guarita": _play_guard()
			"placas": _look(Vector2(320 + 6 * minf(time, 6), 176), 1.0 + minf(time, 6) * .02)
			"chegadas": _play_arrivals()
			"filha": _play_daughter()
			"no_placa": _look(Vector2(320, 172), 1.0 + minf(time, 5) * .025)
			"descida": _play_stairs()
			"eco": _play_echo(delta)
			"mao": _look(Vector2(316, 176), 1.0 + minf(time, 7) * .02)
	super(delta)

func _set_light() -> void:
	var wide := 380.0
	match scene:
		"guarita":
			_mix_tones(PALETTES["guarita"], PALETTES["brasa"], 1.0 if cue in ["cresce", "golpe"] else 0.0)
			if cue in ["cai", "solta", "descansa"]: _mix_tones(PALETTES["guarita"], LIGHTS["lembranca"], .55 - .55 * _gate_up)
			wide = 400.0 + 60.0 * _gate_up
		"placas": _mix_tones(PALETTES["guarita"], PALETTES["brasa"], .15)
		"chegadas": _mix_tones(LIGHTS["ouro"], LIGHTS["lembranca"], _emptied())
		"filha": _mix_tones(LIGHTS["paz"], LIGHTS["lembranca"], .75 * smoothstep(2.2, 5.0, time))
		"no_placa": _mix_tones(LIGHTS["lembranca"], LIGHTS["ouro"], smoothstep(1.2, 3.8, time))
		"descida":
			_mix_tones(PALETTES["eco"], PALETTES["eco"], 0)
			wide = 210.0
		"eco":
			_mix_tones(PALETTES["eco"], PALETTES["irmas"], _split())
			wide = 330.0 + 60.0 * _split()
		"mao":
			_mix_tones(PALETTES["eco"], LIGHTS["ouro"], .25)
			wide = 300.0
	super()
	_radius = wide * _radius / 380.0
	_light_material.set_shader_parameter("radius", _radius)

func _mix_tones(first: Array, second: Array, amount: float) -> void:
	_tones.clear()
	for index in range(10): _tones.append(Color(first[index]).lerp(Color(second[index]), amount))

# ---- Marcações ----

func _play_guard() -> void:
	var keeper = cast["porteiro"]
	var senu = cast["senu"]
	keeper.held = "chave"
	keeper.to_hand = Vector2(64, -166)
	keeper.to_back = Vector2(-10, -120)
	keeper.to_tilt = 0.0
	keeper.to_crouch = 0.0
	keeper.to_lean = .05
	keeper.to_nod = .26
	senu.to_hand = Vector2(34, -118)
	senu.to_nod = -.06
	senu.to_lean = 0.0
	match cue:
		"entra":
			senu.at.x = lerpf(-30, 168, clampf(time / 2.5, 0, 1))
			_look(Vector2(320, 180), 1.0)
		"ergue":
			senu.at.x = 168
			keeper.to_nod = .26 - .3 * smoothstep(.2, 1.2, beat)
			_look(Vector2(346, 172), 1.1)
		"resposta":
			senu.to_hand = Vector2(34, -196)
			keeper.to_nod = .02
			_look(Vector2(262, 184), 1.24)
		"insiste":
			senu.at.x = 168 + 24 * smoothstep(0, .8, beat)
			senu.to_hand = Vector2(86, -188)
			senu.to_lean = .06
			keeper.to_nod = .3
			_look(Vector2(296, 180), 1.14)
		"placa":
			senu.at.x = 192
			keeper.held = "placa"
			keeper.to_hand = Vector2(66, -232)
			keeper.to_nod = .12
			_look(Vector2(384, 148), 2.0)
		"cresce", "golpe":
			senu.at.x = 192 - 26 * smoothstep(.6, 1.6, beat) if cue == "cresce" else 166.0
			senu.to_lean = -.06
			senu.to_crouch = .2
			senu.to_hand = Vector2(60, -150)
			keeper.size = lerpf(.6, .7, smoothstep(0, 2.6, beat)) if cue == "cresce" else .7
			keeper.to_nod = -.2
			keeper.to_lean = -.05
			keeper.to_hand = Vector2(56, -158)
			keeper.to_back = Vector2(-86, -236)
			keeper.to_tilt = -.34
			if cue == "golpe":
				keeper.pace = 9.0
				keeper.to_tilt = 1.12
				keeper.to_hand = Vector2(92, -168)
				keeper.to_lean = .22
			_look(Vector2(324, 176), 1.0 if cue == "cresce" else 1.1)
		"cai", "solta", "descansa":
			senu.at.x = 214
			senu.to_nod = .12
			keeper.pace = 2.0
			keeper.to_crouch = 1.0 if cue != "cai" else smoothstep(.2, 1.0, beat)
			keeper.to_hand = Vector2(58, -190)
			keeper.to_nod = .34
			keeper.to_lean = .16
			_look(Vector2(340, 186), 1.16)
			if cue == "solta":
				keeper.to_nod = -.12
				keeper.to_lean = .06
				_look(Vector2(366, 180), 1.4)
			if cue == "descansa":
				keeper.to_lean = .3
				keeper.to_nod = .5
				keeper.to_hand = Vector2(50, -176)
				_gate_up = smoothstep(.5, 2.4, beat)
				_look(Vector2(340, 180), 1.04)

func _emptied() -> float:
	if cue == "cheio": return 0.0
	return smoothstep(.2, 3.0, beat) if cue == "some" else 1.0

func _play_arrivals() -> void:
	var keeper = cast["porteiro"]
	keeper.to_tilt = .03
	keeper.to_hand = Vector2(60, -160)
	keeper.to_back = Vector2(46, -238 + sin(clock * 4.0) * 10) if cue == "cheio" else Vector2(-6, -118)
	keeper.to_nod = 0.0 if cue == "cheio" else .1
	if cue == "vazio":
		# O mesmo portão, muitos anos depois.
		keeper.kind = "porteiro"
		keeper.to_nod = .3
		keeper.to_lean = .08
	for index in range(6):
		var person = cast["gente%d" % index]
		if cue == "cheio": person.at.x -= .22 if index != 0 else .1
		person.to_hand = Vector2(76, -196 + sin(clock * 5.0 + index) * 14) if index in [0, 2] and cue == "cheio" else Vector2(44, -140)
		if cue == "some": person.to_nod = .2
	_look(Vector2(330, 180), 1.12) if cue != "vazio" else _look(Vector2(300, 178), 1.0)

func _play_daughter() -> void:
	var father = cast["porteiro"]
	var girl = cast["filha"]
	var lost := smoothstep(2.4, 4.8, time)
	father.to_crouch = 1.0
	father.to_lean = .1
	father.to_nod = .05 + .3 * lost
	father.to_hand = Vector2(76, -190)
	father.to_back = Vector2(52, -150)
	girl.to_hand = Vector2(78, -178) if time < 2.4 else Vector2(40, -140)
	girl.to_nod = -.12
	_look(Vector2(318, 196), 1.42 - .1 * lost)

func _play_stairs() -> void:
	var senu = cast["senu"]
	var down := clampf(time / 5.2, 0, 1)
	senu.at = Vector2(150, 96).lerp(Vector2(402, 262), down)
	senu.to_hand = Vector2(74, -196)
	senu.to_nod = .1
	senu.to_lean = .04
	heart = senu.at + Vector2(32, -70)
	_look(Vector2(260, 130).lerp(Vector2(372, 196), smoothstep(0, 1, down)), 1.12)

## De 0 a 1 enquanto a sombra de Senu se abre nas duas Irmãs.
func _split() -> float:
	return smoothstep(.5, 2.4, beat) if cue == "irmas" else 0.0

func _play_echo(_delta: float) -> void:
	var senu = cast["senu"]
	var shade = cast["sombra"]
	senu.to_hand = Vector2(74, -200)
	senu.to_nod = 0.0
	senu.to_back = Vector2(-6, -118)
	senu.to_lean = 0.0
	match cue:
		"chama", "devolve":
			senu.to_back = Vector2(52, -250) if cue == "chama" else Vector2(-6, -118)
			_look(Vector2(322, 178), 1.06)
		"apresenta":
			senu.to_back = Vector2(34, -196)
			_look(Vector2(304, 180), 1.14)
		"torce": _look(Vector2(350, 176), 1.08)
		"nega":
			senu.to_lean = -.05
			_look(Vector2(300, 180), 1.18)
		"sozinha":
			senu.to_nod = -.12
			_look(Vector2(356, 174), 1.1)
		"irmas":
			senu.to_lean = -.1
			senu.to_nod = -.14
			senu.at.x = 196 - 18 * smoothstep(.8, 1.8, beat)
			_look(Vector2(330, 178), 1.0)
	# A sombra repete o corpo com atraso. Depois da primeira resposta errada, faz o que quer.
	_past.append([time, senu.to_hand, senu.to_back, senu.to_nod, senu.to_lean])
	while _past.size() > 1 and float(_past[1][0]) < time - .7: _past.pop_front()
	shade.to_hand = _past[0][1]
	shade.to_back = _past[0][2]
	shade.to_nod = _past[0][3]
	shade.to_lean = _past[0][4]
	if cue == "torce":
		shade.to_back = Vector2(-60, -210)
		shade.to_nod = .16
	if cue in ["sozinha", "irmas"]:
		shade.facing = -1.0
		shade.to_hand = Vector2(96, -206)
		shade.to_back = Vector2(-20, -128)
		shade.to_nod = .14
		shade.to_lean = .1
	var apart := _split()
	cast["irma_a"].at.x = 418 - 62 * apart
	cast["irma_b"].at.x = 430 + 62 * apart
	cast["irma_a"].to_nod = .05 * sin(clock * .8)
	cast["irma_b"].to_nod = .05 * sin(clock * .8 - .9)

# ---- Desenho ----

func _draw() -> void:
	if _tones.is_empty(): return
	match scene:
		"guarita": _draw_guard()
		"placas": _draw_plates()
		"chegadas": _draw_arrivals()
		"filha": _draw_daughter()
		"no_placa": _draw_plate_knot()
		"descida": _draw_stairs()
		"eco": _draw_echo()
		"mao": _draw_hand()

## Corrente que pende entre dois pontos, com sinos.
func _chain(view: Transform2D, a: Vector2, b: Vector2, sag: float, tone: Color, bells := 0) -> void:
	var line_points := PackedVector2Array()
	for index in range(17):
		var along := index / 16.0
		line_points.append(view * (a.lerp(b, along) + Vector2(sin(clock * .8 + along * 3.0), sag * 4.0 * along * (1.0 - along))))
	for index in range(16):
		draw_line(line_points[index], line_points[index + 1], tone, 2.6 if index % 2 else 1.3)
	for index in range(bells):
		var along := (index + 1.0) / (bells + 1.0)
		var at := a.lerp(b, along) + Vector2(0, sag * 4.0 * along * (1.0 - along))
		var ringing := .5 if cue in ["cresce", "golpe"] else .12
		var hung := view * Transform2D(sin(clock * (2.0 + ringing * 8.0) + index) * ringing, at)
		for outline: PackedVector2Array in Shapes.piece("sino"): draw_colored_polygon(hung * outline, tone)

func _brazier(view: Transform2D, x: float, y: float, tall: float, fire: float) -> void:
	draw_colored_polygon(view * PackedVector2Array([Vector2(x - 13, y - tall), Vector2(x + 13, y - tall), Vector2(x + 7, y - tall + 9), Vector2(x + 3, y - tall + 11), Vector2(x + 4, y), Vector2(x - 4, y), Vector2(x - 3, y - tall + 11), Vector2(x - 7, y - tall + 9)]), ink())
	if fire > .05:
		_flames(view, x - 11, y - tall, 22, 34 * fire, 5, _tones[1], x)
		_flames(view, x - 6, y - tall, 12, 19 * fire, 3, _tones[0], x + 4)

func _banner(view: Transform2D, x: float, y: float, tone: Color, sign_tone: Color) -> void:
	var sway := sin(clock * .9 + x) * 2.0
	draw_colored_polygon(view * PackedVector2Array([Vector2(x - 15, y), Vector2(x + 15, y), Vector2(x + 14 + sway, y + 88), Vector2(x + 6 + sway, y + 78), Vector2(x + sway, y + 94), Vector2(x - 7 + sway, y + 80), Vector2(x - 14 + sway, y + 86)]), tone)
	draw_arc(view * Vector2(x, y + 24), 5.5 * zoom, 0, TAU, 14, sign_tone, 2)
	draw_line(view * Vector2(x, y + 30), view * Vector2(x + sway * .6, y + 58), sign_tone, 2.4)
	draw_line(view * Vector2(x - 8, y + 37), view * Vector2(x + 8, y + 37), sign_tone, 2.4)

func _draw_guard() -> void:
	var back := _layer(.3)
	var over := cue in ["cai", "solta", "descansa"]
	for index in range(3): _boat(back, 60 + index * 74, 236 - index * 4, .15 + .03 * index, far(), 0, 0)
	_box(back, -100, 236, 900, 60, far())
	_shape(back, "obelisco", Vector2(186, 262), .44, far())
	var gate := _layer(.7)
	# O portão das Catacumbas: o vão é a luz da cena, e a grade só sobe no fim.
	_box(gate, DOOR - 58, 92, 116, 190, _tones[1])
	_box(gate, DOOR - 36, 92, 72, 190, _tones[0].lerp(_tones[1], .35))
	var lift := _gate_up * 170.0
	for bar in range(7): _box(gate, DOOR - 54 + bar * 17, 80, 3, 200 - lift, mid())
	for row in range(5):
		if 100 + row * 38 < 280 - lift: _box(gate, DOOR - 58, 100 + row * 38, 116, 3, mid())
	for side: float in [-1.0, 1.0]:
		var pillar := PackedVector2Array([Vector2(DOOR + side * 58, 284), Vector2(DOOR + side * 58, 58), Vector2(DOOR + side * 112, 58), Vector2(DOOR + side * 126, 284)])
		draw_colored_polygon(gate * pillar, mid())
		_banner(gate, DOOR + side * 88, 84, ink().lerp(mid(), .35), _tones[2])
	_box(gate, DOOR - 128, 36, 256, 58, mid())
	_box(gate, DOOR - 136, 27, 272, 11, mid())
	draw_circle(gate * Vector2(DOOR, 64), 14 * zoom, _tones[2])
	draw_circle(gate * Vector2(DOOR, 64), 8 * zoom, mid())
	_chain(gate, Vector2(DOOR - 58, 96), Vector2(DOOR + 58, 96), 9, ink(), 3)
	var view := _layer(1)
	_chain(view, Vector2(70, 40), Vector2(DOOR - 118, 66), 24, ink(), 4)
	_box(view, -200, FLOOR - 1, 1100, 200, ink())
	_brazier(view, 268, FLOOR, 44, .15 if over else 1.0)
	_brazier(view, 548, FLOOR, 44, .15 if over else 1.0)
	_actor("porteiro", view)
	_actor("senu", view)
	if cue == "solta": _free_names(view, Vector2(KEEPER_SPOT, 200))
	var close := _layer(1.35)
	for edge: float in [18.0, 624.0]:
		_box(close, edge - 24, -80, 48, 420, ink())
		_box(close, edge - 32, 262, 64, 60, ink())
	if cue in ["cresce", "golpe"]: _sparks(_layer(.9), 70, Rect2(120, 20, 460, 250), _tones[1], 40)

## Os nomes que ele guardava sobem das placas e vão embora.
func _free_names(view: Transform2D, from: Vector2) -> void:
	for index in range(12):
		var life := fposmod(beat * .2 - index * .085, 1.0)
		if beat * .2 < index * .085: continue
		var out := Vector2(sin(index * 2.4) * 150.0 * life, -life * 170.0)
		_name(view, from + out, index + 5, maxf(0.0, life * 1.3 - .3), 1.2)

func _plate(view: Transform2D, x: float, top: float, size: float, salt: int, gone: float) -> void:
	var swing := sin(clock * .9 + salt * 1.7) * .025
	var hung := view * Transform2D(swing, Vector2(x, -60))
	draw_line(hung * Vector2(0, 0), hung * Vector2(0, top + 60), ink(), 2.2)
	for outline: PackedVector2Array in Shapes.piece("placa"): draw_colored_polygon(hung * Transform2D(0, Vector2(size, size), 0, Vector2(0, top + 58)) * outline, ink())
	if salt >= 0:
		for row in range(3): _name(view, Vector2(x + sin(swing) * -top, top + size * (12 + row * 14)), salt * 3 + row, gone, size * .56)

## De perto: as placas de quem já passou por ali, e a mão que procura.
func _draw_plates() -> void:
	var back := _layer(.35)
	for index in range(9):
		var x := 20 + index * 78.0
		draw_line(back * Vector2(x, -40), back * Vector2(x, 60 + index * 37 % 60), mid(), 1.4)
		_shape(back, "placa", Vector2(x, 58 + index * 37 % 60), 1.1, mid())
	var view := _layer(1)
	var lost := smoothstep(.3, 3.0, beat) if cue == "falta" else 0.0
	var spots := [[92, 60, 2.0], [194, 96, 2.3], [312, 66, 2.7], [432, 104, 2.2], [540, 58, 2.1]]
	for index in range(5): _plate(view, spots[index][0], spots[index][1], spots[index][2], index + 1, clampf(lost * 1.7 - absf(index - 2) * .28, 0, 1))
	# A mão corre as placas uma a uma e para na do meio.
	var reach := lerpf(700, 430, smoothstep(0, 1.6, time)) - (24.0 * sin(time * 1.6) if cue == "falta" else 0.0)
	var palm := view * Transform2D(0, Vector2(-1.1, 1.1), 0, Vector2(reach + 26, 214)) * Transform2D(-.16, Vector2.ZERO)
	for outline: PackedVector2Array in Shapes.piece("mao_grande"): draw_colored_polygon(palm * outline, ink())
	draw_colored_polygon(palm * PackedVector2Array([Vector2(-104, -44), Vector2(-420, -90), Vector2(-420, 170), Vector2(-104, 46)]), ink())

func _draw_arrivals() -> void:
	var gone := _emptied()
	_gulls(_layer(.08), far())
	_city()
	_water(_layer(.4), HORIZON)
	var view := _layer(1)
	for index in range(3):
		var at := Vector2(330 + index * 122, 262 - index * 3)
		if gone < .98: _boat(_layer(.7), at.x, at.y, .24, mid().lerp(ink(), .4).lerp(sea().lerp(far(), .5), gone), 1, 0)
	_box(view, -200, FLOOR - 1, 1100, 200, ink())
	# O arco do porto, atrás do guarda.
	_box(view, 92, 100, 26, 190, ink())
	_box(view, 230, 100, 22, 190, mid().lerp(ink(), .55))
	_box(view, 80, 82, 184, 20, ink())
	_chain(view, Vector2(118, 102), Vector2(230, 102), 7, ink(), 3)
	for index in range(6):
		var id := "gente%d" % index
		var person = cast[id]
		var own := clampf(gone * 1.8 - index * .14, 0, 1)
		if own < 1.0: person.draw(self, view, _ghost(person.at - Vector2(0, 60), 1.0 - own, ink()))
		if own < 1.0 and beat + (9.0 if cue != "cheio" else 0.0) > .4 + index * .35: _name(view, person.at + Vector2(0, -330 * person.size - 6 - 26 * own), index, own, 1.35)
	_actor("porteiro", view)

func _draw_daughter() -> void:
	var back := _layer(.3)
	_temple(back, 330, 268, 420, 186, 7, far())
	var view := _layer(1)
	# A porta de casa, uma lamparina e as jarras.
	_box(view, 446, 116, 12, 170, ink())
	_box(view, 446, 106, 120, 12, ink())
	_box(view, 560, 106, 200, 190, ink())
	draw_line(view * Vector2(330, -40), view * Vector2(330 + sin(clock) * 2, 96), ink(), 1)
	_box(view, 322 + sin(clock) * 2, 96, 16, 4, ink())
	_flames(view, 326 + sin(clock) * 2, 96, 8, 13 * (1.0 - .6 * smoothstep(2.4, 4.8, time)), 2, _tones[0], 3)
	for jar: Array in [[128, .5], [152, .38], [420, .3]]: _shape(view, "jarra", Vector2(jar[0], FLOOR), jar[1], ink())
	_box(view, -200, FLOOR - 1, 1100, 200, ink())
	_actor("porteiro", view)
	var lost := smoothstep(2.6, 5.0, time)
	var girl = cast["filha"]
	if lost < .97: girl.draw(self, view, _ghost(girl.at - Vector2(0, 44), 1.0 - lost, ink()))
	if time > .6 and lost < 1: _name(view, girl.at + Vector2(0, -100 - 20 * lost), 21, lost, 1.5)

## A placa vazia na mão de Senu. Sem nome para escrever, ele dá um nó.
func _draw_plate_knot() -> void:
	var view := _layer(1)
	var tight := smoothstep(.6, 2.8, time)
	var centre := Vector2(320, 92)
	for index in range(7): _plate(_layer(.4), 40 + index * 94, 20 + index * 53 % 40, 1.0, -1, 0)
	draw_polyline(view * PackedVector2Array([Vector2(320, -60), Vector2(318 + sin(clock) * 1.5, 20), centre]), ink(), 5)
	_shape(view, "placa", Vector2(320, 108), 2.9, ink())
	draw_circle(view * Vector2(320, 122), 5 * zoom, _tones[1])
	var rim := PackedVector2Array()
	for point: Vector2 in Shapes.piece("placa")[0]: rim.append(view * (Vector2(320, 188) + (point - Vector2(0, 27.5)) * 2.5))
	rim.append(rim[0])
	draw_polyline(rim, _tones[3].lerp(_tones[1], .35), 1.2)
	for turn in range(3):
		var loop := PackedVector2Array()
		var wide := lerpf(44.0 - turn * 8, 13.0 - turn * 2, tight)
		var tall := lerpf(30.0 - turn * 5, 9.0, tight)
		for index in range(25):
			var angle := TAU * index / 24.0
			loop.append(view * (centre + Vector2(cos(angle + turn * .9) * wide + sin(angle * 2) * wide * .25, sin(angle) * tall)))
		draw_polyline(loop, ink(), 6)
	var pull := sin(clock * 1.8) * 4.0 * (1.0 - tight)
	draw_polyline(view * PackedVector2Array([centre + Vector2(-150, 30 + pull), centre + Vector2(-60, 14), centre, centre + Vector2(60, 12), centre + Vector2(150, 26 - pull)]), ink(), 5)
	var apart := lerpf(86, 124, tight)
	for side: float in [-1.0, 1.0]:
		var palm := view * Transform2D(0, Vector2(-side * .95, .95), 0, Vector2(320 + side * (apart + 84), 118 - pull * side)) * Transform2D(-.12, Vector2.ZERO)
		for outline: PackedVector2Array in Shapes.piece("mao_grande"): draw_colored_polygon(palm * outline, ink())
		draw_colored_polygon(palm * PackedVector2Array([Vector2(-104, -44), Vector2(-420, -60), Vector2(-420, 190), Vector2(-104, 46)]), ink())
	if tight > .9:
		var size := 5.0 * clampf((time - 2.7) * 1.4, 0, 1)
		var at := view * centre
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size - 1), at + Vector2(size + 1, 0), at + Vector2(0, size + 1), at + Vector2(-size - 1, 0)]), _tones[0])

func _niches(view: Transform2D, tone: Color) -> void:
	for row in range(3):
		for column in range(9):
			var at := Vector2(24 + column * 74, 66 + row * 66)
			_box(view, at.x - 22, at.y - 34, 44, 40, tone)
			match (row * 5 + column * 3) % 4:
				0: _shape(view, "jarra", at + Vector2(0, 6), .42, far())
				1:
					draw_circle(view * (at + Vector2(0, -6)), 9 * zoom, far())
					_box(view, at.x - 5, at.y, 10, 6, far())
					for eye: float in [-3.5, 3.5]: draw_circle(view * (at + Vector2(eye, -5)), 2.2 * zoom, tone)
				2: _box(view, at.x - 17, at.y - 4, 34, 9, far())

func _draw_stairs() -> void:
	_niches(_layer(.5), mid().lerp(ink(), .45))
	var view := _layer(1)
	# O teto desce junto com a escada; em cima fica um resto da luz do porto.
	draw_colored_polygon(view * PackedVector2Array([Vector2(-200, -120), Vector2(900, -120), Vector2(900, 150), Vector2(470, 150), Vector2(190, -24), Vector2(-200, -24)]), ink())
	_box(view, 40, -24, 66, 122, _tones[2])
	var steps := PackedVector2Array([Vector2(-200, 500), Vector2(-200, 97), Vector2(142, 97)])
	for index in range(12):
		steps.append(Vector2(142 + index * 22.6, 97 + (index + 1) * 14.8))
		steps.append(Vector2(142 + (index + 1) * 22.6, 97 + (index + 1) * 14.8))
	steps.append_array([Vector2(900, 97 + 12 * 14.8), Vector2(900, 500)])
	draw_colored_polygon(view * steps, ink())
	_actor("senu", view)
	_torch("senu", view)
	_sparks(view, 30, Rect2(heart.x - 60, heart.y - 70, 120, 110), _tones[1], 18)

func _draw_echo() -> void:
	var wall := _layer(.45)
	_niches(wall, mid().lerp(ink(), .5))
	# A sombra de Senu na parede. É ela quem responde.
	var apart := _split()
	var shade = cast["sombra"]
	var tone := mid().lerp(ink(), .72)
	if apart < .98: shade.draw(self, _layer(.6), _ghost(Vector2(424, 170), 1.0 - apart, tone) if apart > 0 else tone)
	if apart > .02:
		for id: String in ["irma_a", "irma_b"]:
			cast[id].draw(self, _layer(.6), _ghost(cast[id].at - Vector2(0, 150), apart, tone))
			var face: Vector2 = _layer(.6) * (cast[id].at + Vector2(cast[id].facing * 13, -274) * cast[id].size)
			draw_rect(Rect2(face, Vector2(4, 1.6) * zoom), tone.lerp(_tones[0], smoothstep(1.6, 2.6, beat)))
	var view := _layer(1)
	_box(view, -200, FLOOR - 1, 1100, 200, ink())
	for column: Array in [[92, 34], [566, 40]]:
		_box(view, column[0] - column[1] * .5, -80, column[1], 400, ink())
		_box(view, column[0] - column[1] * .5 - 7, 60, column[1] + 14, 7, ink())
	_shape(view, "jarra", Vector2(522, FLOOR), .4, ink())
	_shape(view, "jarra", Vector2(130, FLOOR), .34, ink())
	_actor("senu", view)
	_torch("senu", view)
	# Cada palavra anda pela parede em anéis.
	if speaker == "ECO":
		for ring in range(3):
			var grown := fposmod(beat * .7 + ring * .33, 1.0)
			draw_arc(_layer(.6) * Vector2(424, 90), 24 + grown * 190, 0, TAU, 48, Color(_tones[1], .32 * (1.0 - grown)), 1.4)

## Mais fundo: alguém escreve o nome de Senu na parede, com o embrulho de Iri ao lado.
func _draw_hand() -> void:
	var view := _layer(1)
	for row in range(5):
		for column in range(9):
			var at := Vector2(40 + column * 72, 20 + row * 52)
			if absf(at.x - 288) < 130 and absf(at.y - 130) < 60: continue
			_name(_layer(.6), at, row * 11 + column, .12, 1.9)
	var centre := Vector2(288, 124)
	var ring := PackedVector2Array()
	for index in range(41):
		var turn := TAU * index / 40.0
		ring.append(view * (centre + Vector2(cos(turn) * 92, signf(sin(turn)) * pow(absf(sin(turn)), .7) * 42)))
	draw_colored_polygon(ring, ink())
	_box(view, centre.x + 92, centre.y - 40, 8, 80, ink())
	var written := clampf((time - .4) / 3.4, 0, 1)
	for index in range(4):
		var amount := clampf(written * 4.0 - index, 0, 1)
		if amount > .02: _sign(view, centre + Vector2(index * 38 - 57, 0), index, _tones[2].lerp(_tones[0], amount), amount)
	# Pronto o nome, o cálamo volta ao primeiro sinal e o risca.
	var cross := smoothstep(4.4, 5.2, time)
	if cross > 0: draw_line(view * (centre + Vector2(-76, 16)), view * (centre + Vector2(-76, 16)).lerp(view * (centre + Vector2(-40, -18)), cross), _tones[2], 4)
	var pen := centre + Vector2(written * 152 - 76, 14 + sin(clock * 9.0) * 5.0 * (1.0 if written < 1.0 else 0.0))
	pen = pen.lerp(centre + Vector2(-76, 16), smoothstep(3.7, 4.4, time)).lerp(centre + Vector2(-40, -18), cross)
	var grip := pen + Vector2(66, 54)
	draw_line(view * pen, view * (grip + Vector2(38, 26)), ink(), 5)
	var palm := view * Transform2D(0, Vector2(-.86, .86), 0, grip + Vector2(66, 14)) * Transform2D(-.3, Vector2.ZERO)
	for outline: PackedVector2Array in Shapes.piece("mao_grande"): draw_colored_polygon(palm * outline, ink())
	draw_colored_polygon(palm * PackedVector2Array([Vector2(-104, -44), Vector2(-460, -120), Vector2(-460, 210), Vector2(-104, 46)]), ink())
	_box(view, -200, 258, 1100, 200, ink())
	_shape(view, "trouxa", Vector2(132, 260), 1.5, ink())
	draw_line(view * Vector2(78, 236), view * Vector2(186, 236), _tones[3].lerp(_tones[1], .4), 1.5)
	draw_line(view * Vector2(130, 210), view * Vector2(130, 258), _tones[3].lerp(_tones[1], .4), 1.5)

## Os mesmos quatro sinais do cartucho da lição de Iri, na abertura.
func _sign(view: Transform2D, at: Vector2, index: int, tone: Color, amount: float) -> void:
	var place := view * Transform2D(0, Vector2(1.5, 1.5), 0, at)
	match index:
		0:
			draw_circle(place * Vector2.ZERO, 13.5 * zoom * amount, tone)
			draw_circle(place * Vector2.ZERO, 4.5 * zoom, ink())
		1: draw_colored_polygon(place * PackedVector2Array([Vector2(-1.5, 14), Vector2(-1.5, 0), Vector2(-6, -5), Vector2(-4, -15), Vector2(2, -12), Vector2(5, -5), Vector2(1.5, 0), Vector2(1.5, 14)]), tone)
		2:
			for row in range(3):
				var wave := PackedVector2Array()
				for step in range(7): wave.append(place * Vector2(-9 + step * 3, -8 + row * 8 + (3 if step % 2 else 0)))
				draw_polyline(wave, tone, 3 * zoom)
		3:
			draw_colored_polygon(place * PackedVector2Array([Vector2(-9, 6), Vector2(-3, -3), Vector2(1, -5), Vector2(2, -11), Vector2(6, -13), Vector2(11, -10), Vector2(7, -9), Vector2(7, -2), Vector2(4, 4), Vector2(-2, 6)]), tone)
			_box(place, 0, 5, 1.6, 8, tone)
			_box(place, 3, 5, 1.6, 8, tone)
