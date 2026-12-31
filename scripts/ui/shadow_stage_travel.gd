extends "res://scripts/ui/shadow_stage.gd"
## A travessia entre duas torres em teatro de sombras (tower_travel_scene.gd). Senu sai da pedra
## de origem feito luz, anda sobre a água parada de uma noite sem lugar, os véus se abrem à
## passagem dele e a outra pedra acende quando ele chega. Só usa os bonecos, as peças e as luzes
## que o teatro já tem; daqui são o totem de perfil, os véus e o reflexo.

const LENGTH := 4.4
const GROUND := 206.0
const START := 300.0
const TRIP := 760.0
const DEPART := .55
const ARRIVE := 3.55
const SENU_SIZE := .34
const VEILS := [124.0, 226.0, 328.0, 430.0, 532.0, 634.0]
const ECHO := ["f6e6b8", "c99f62", "566055", "182b2f", "070d11", "2c4446", "1e3336", "04080a", "10191b", "c99f62"]
## Quanto a paisagem acompanha a câmera.
const LAND := .5

## O que se vê atrás de cada torre.
const PLACES := {
	"hub": "santuario", "market_rest": "mercado", "caravan_rest": "caravanas", "oracle_rest": "observatorio",
	"cistern_rest": "cisterna", "s1": "cais", "isle_rest": "ilha", "well_rest": "catacumbas", "lament_rest": "catacumbas",
	"vida_rest": "santuario",
}

var from_tower := "hub"
var to_tower := "hub"
## Quem viaja para o oeste atravessa o pano da direita para a esquerda.
var westward := false
var _ripples: Array = []
var _last_step := 0

func open_scene(which: String) -> void:
	super(which)
	_ripples.clear()
	_last_step = 0
	var senu = _add("senu", "senu", Vector2(START + 34, GROUND), 1, SENU_SIZE)
	senu.pace = 7.0
	senu.settle()
	tick(0.0)

## 0 na pedra de origem, 1 na de destino.
func crossing() -> float:
	var k := clampf((time - DEPART) / (ARRIVE - DEPART), 0, 1)
	return lerpf(k, smoothstep(0, 1, k), .7)

## A noite sem lugar no meio do caminho.
func _night() -> float:
	return smoothstep(.04, .3, crossing()) * (1.0 - smoothstep(.72, .97, crossing()))

func tick(delta: float) -> void:
	if cast.has("senu"):
		var senu = cast["senu"]
		var gone := crossing()
		senu.at.x = START + 34 + (TRIP - 68) * gone
		senu.rest()
		if gone <= 0:
			senu.to_back = Vector2(-62, -170)
			senu.to_nod = -.05
		elif gone < 1:
			senu.to_lean = .1
			senu.to_hand = Vector2(58, -160)
		else:
			senu.to_hand = Vector2(76, -176)
			senu.to_nod = -.08
		cam = Vector2(320 + (TRIP - 20) * gone, 180)
		cam_to = cam
		var step := floori(senu.step / PI)
		if step != _last_step and gone > 0 and gone < 1: _ripples.append({"x": senu.at.x + 6, "age": 0.0})
		_last_step = step
	for ripple in _ripples: ripple["age"] += delta
	_ripples = _ripples.filter(func(ripple): return ripple["age"] < 1.3)
	super(delta)

func _layer(depth: float) -> Transform2D:
	var view := super(depth)
	return Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(640, 0)) * view if westward else view

func _set_light() -> void:
	_mix(_dusk(from_tower) if crossing() < .5 else _dusk(to_tower), LIGHTS["noite"], _night())
	# A luz sai da pedra, vira lua no meio do caminho e assenta na pedra de chegada.
	var gone := crossing()
	var stone := _layer(1) * Vector2(START if gone < .5 else START + TRIP, GROUND - 84)
	heart = stone.lerp(Vector2(320, 92), smoothstep(0, .25, gone) * (1.0 - smoothstep(.75, 1, gone)))
	_radius = lerpf(330.0, 380.0, _night()) + 26.0 * _touch()
	_radius *= 1.0 + sin(clock * 5.3) * .006
	var vectors: Array[Vector3] = []
	for index in range(5): vectors.append(Vector3(_tones[index].r, _tones[index].g, _tones[index].b))
	_light_material.set_shader_parameter("tones", vectors)
	_light_material.set_shader_parameter("stops", PackedFloat32Array(STOPS))
	_light_material.set_shader_parameter("centre", heart)
	_light_material.set_shader_parameter("radius", _radius)
	_light_material.set_shader_parameter("lamp", lamp)

## A mão de Senu na pedra de chegada.
func _touch() -> float:
	return smoothstep(ARRIVE, ARRIVE + .5, time)

static func _dusk(tower: String) -> Array:
	return ECHO if PLACES.get(tower, "") == "catacumbas" else LIGHTS["ouro"]

func _mix(first: Array, second: Array, amount: float) -> void:
	_tones.clear()
	for index in range(10): _tones.append(Color(first[index]).lerp(Color(second[index]), amount))

# ---- Desenho ----

func _draw() -> void:
	if _tones.is_empty() or not cast.has("senu"): return
	_stars()
	var land := _layer(LAND)
	_box(land, -200, GROUND - 4, 1500, 6, far())
	_landscape(land, far())
	_box(_layer(1), -400, GROUND, 2200, 300, sea())
	# A água devolve a paisagem mais escura e Senu feito luz.
	_landscape(land * _mirror(.55), sea().lerp(far(), .4))
	_reflections()
	var view := _layer(1)
	_totem(view * _mirror(.6), START, sea().lerp(ink(), .6), 0)
	_totem(view * _mirror(.6), START + TRIP, sea().lerp(ink(), .6), 0)
	_senu(view * _mirror(.72), sea().lerp(_tones[0], .5))
	_thread(view)
	for x: float in VEILS: _veil(view, START + x, false)
	_totem(view, START, ink(), 1.0 - smoothstep(.1, .3, crossing()))
	_totem(view, START + TRIP, ink(), maxf(smoothstep(.8, 1, crossing()) * .35, _touch()))
	_senu(view, ink())
	for x: float in VEILS: _veil(view, START + x, true)
	_memories(view)

## Senu nasce da luz da primeira pedra e volta a ser luz na segunda.
func _senu(view: Transform2D, tone: Color) -> void:
	var solid := smoothstep(.05, .5, time) * (1.0 - .8 * smoothstep(ARRIVE + .35, LENGTH, time))
	_actor("senu", view, _tones[0].lerp(tone, solid))

## Reflexo: a mesma cena de cabeça para baixo, achatada na linha da água.
func _mirror(squash: float) -> Transform2D:
	return Transform2D(Vector2(1, 0), Vector2(sin(clock * 1.7) * .02, -squash), Vector2(0, GROUND * (1.0 + squash)))

func _stars() -> void:
	var sky := _layer(.06)
	var lit := _night()
	if lit < .02: return
	for index in range(90):
		var at := Vector2(fposmod(index * 97.3, 720.0) - 20, fposmod(index * 41.7, 186.0))
		if fposmod(sin(index * 3.1 + clock * .7) * 7.0, 1.0) < .16 or fposmod(index * .61, 1.0) > lit: continue
		var tone := _tones[2].lerp(_tones[0], fposmod(index * .37, 1.0))
		draw_rect(Rect2((sky * at).round(), Vector2.ONE), tone)
		draw_rect(Rect2((sky * Vector2(at.x, GROUND + 4 + (GROUND - at.y) * .42)).round(), Vector2.ONE), sea().lerp(tone, .5))
	draw_circle(Vector2(320, 92), 23 * lit, _tones[0])

func _reflections() -> void:
	for row in range(8):
		var wide := (120.0 - row * 9.0) * (.72 + .28 * sin(clock * 1.1 + row * 2.2))
		var at := heart.x + sin(clock * .7 + row * 1.9) * (5 + row * 2.0)
		draw_rect(Rect2(at - wide * .5, GROUND + 5 + row * 9, wide, 1.5), sea().lerp(glint(), .5 - row * .05))
	for index in range(16):
		var x := fposmod(index * 83.0 - cam.x * .8, 760.0) - 60.0
		if westward: x = 640.0 - x
		draw_rect(Rect2(x, GROUND + 8 + (index * 5) % 58, 22 + index % 3 * 12, 1), sea().lerp(glint(), .22))
	var view := _layer(1)
	for ripple in _ripples:
		var age: float = ripple["age"] / 1.3
		var ring := PackedVector2Array()
		for index in range(21): ring.append(view * Vector2(ripple["x"] + cos(TAU * index / 20.0) * (5 + 34 * age), GROUND + 5 + sin(TAU * index / 20.0) * (1.5 + 6 * age)))
		draw_polyline(ring, sea().lerp(_tones[0], .7 * (1.0 - age)), 1.0)

## O fio de luz que liga as duas pedras corre à frente de Senu.
func _thread(view: Transform2D) -> void:
	var tip := START + 14 + (TRIP - 28) * clampf((time - .15) / 2.9, 0, 1)
	var tail := maxf(START + 14, cast["senu"].at.x - 150)
	if tip <= tail: return
	var x := tail
	while x < tip:
		var near := 1.0 - clampf(absf(x - cast["senu"].at.x) / 330.0, 0, 1)
		_box(view, x, GROUND + sin(x * .05 + clock * 3.0) * 1.2, 9, 1.6, sea().lerp(_tones[0], .25 + .75 * near))
		x += 12.0
	if time < 3.05: _spark(view * Vector2(tip, GROUND), 3.0)

func _spark(at: Vector2, size: float) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size * 1.5), at + Vector2(size, 0), at + Vector2(0, size * 1.5), at + Vector2(-size, 0)]), _tones[0])

## O totem das torres de perfil: dois degraus, três lances e a ponta, com o veio do ankh.
func _totem(view: Transform2D, x: float, tone: Color, glow: float) -> void:
	_box(view, x - 36, GROUND - 10, 72, 10, tone)
	_box(view, x - 27, GROUND - 26, 54, 17, tone)
	for part: Array in [[17.5, 26, 70], [16, 69, 104], [14.5, 103, 136]]: _box(view, x - part[0], GROUND - part[2], part[0] * 2, part[2] - part[1], tone)
	draw_colored_polygon(view * PackedVector2Array([Vector2(x - 14.5, GROUND - 135), Vector2(x, GROUND - 162), Vector2(x + 14.5, GROUND - 135)]), tone)
	if glow <= .01: return
	var lit := tone.lerp(_tones[0], glow)
	# A luz sobe do ponto da mão até o ankh.
	var top := lerpf(44.0, 98.0, minf(1.0, glow * 1.5))
	_box(view, x - 1, GROUND - top, 2, top - 38, lit)
	if glow < .6: return
	_box(view, x - 6, GROUND - 99, 12, 2, lit)
	var ring := PackedVector2Array()
	for index in range(13): ring.append(view * Vector2(x + sin(TAU * index / 12.0) * 4.0, GROUND - 106 + cos(TAU * index / 12.0) * 6.5))
	draw_polyline(ring, lit, 2.0)
	for index in range(14):
		var rise := fposmod(index * .137 + clock * .55, 1.0)
		draw_rect(Rect2((view * Vector2(x + sin(index * 2.4) * (12 + 16 * rise), GROUND - 40 - rise * 118)).round(), Vector2(2, 2) if index % 3 == 0 else Vector2.ONE), _tones[0])

## Um véu do alto até a água. As duas folhas se recolhem quando Senu passa; uma fica atrás dele.
func _veil(view: Transform2D, x: float, front: bool) -> void:
	var near: float = cast["senu"].at.x - x
	var open := smoothstep(-52.0, 6.0, near)
	var side := -1.0 if front else 1.0
	var outer := x + side * 25.0
	var edge := PackedVector2Array()
	var hem := PackedVector2Array()
	for row in range(15):
		var down := row / 14.0
		var y := -24.0 + (GROUND + 20.0) * down
		var wave := sin(clock * 2.2 + down * 5.0 + x) * (2.0 + 5.0 * open) * down
		var pulled := open * smoothstep(0, .62, down) * (24.0 - 9.0 * smoothstep(.62, 1.0, down))
		edge.append(view * Vector2(x + side * pulled + wave, y))
		hem.append(view * Vector2(outer + wave * .5 + side * open * 4.0 * sin(down * PI), y))
	var cloth := edge.duplicate()
	var back := hem.duplicate()
	back.reverse()
	cloth.append_array(back)
	draw_colored_polygon(cloth, Color(mid().lerp(ink(), .35), .8 if front else .62))
	for fold in [.35, .68]:
		var line := PackedVector2Array()
		for row in range(15): line.append(edge[row].lerp(hem[row], fold))
		draw_polyline(line, Color(ink(), .35), 1.0)
	draw_polyline(edge, mid().lerp(_tones[0], .25 + .75 * _pulse(near, -40.0, 90.0)), 1.6)

## Restos de nomes que sobem da água enquanto ele atravessa.
func _memories(view: Transform2D) -> void:
	for index in range(8):
		var x := START + 84 + index * 84.0
		var gone := clampf((cast["senu"].at.x + 60 - x) / 260.0, 0, 1)
		if gone > 0 and gone < 1: _name(view, Vector2(x + 14 * gone, GROUND - 14 - gone * 96 - (index * 23) % 30), index + 5, gone)

func _landscape(view: Transform2D, tone: Color) -> void:
	_place(view, PLACES.get(from_tower, ""), 238, tone)
	_place(view, PLACES.get(to_tower, ""), 396 + TRIP * LAND, tone)
	# Entre um lugar e outro, só o horizonte e uma vela.
	_boat(view, 470 + time * 5, GROUND + 2, .2, tone, 1)

func _place(view: Transform2D, which: String, x: float, tone: Color) -> void:
	var y := GROUND
	match which:
		"santuario":
			_temple(view, x, y, 150, 74, 6, tone)
			_shape(view, "obelisco", Vector2(x - 104, y), .27, tone)
			_shape(view, "obelisco", Vector2(x + 104, y), .27, tone)
		"mercado":
			for stall: Array in [[-96, 58, 34], [-28, 66, 44], [48, 60, 36]]:
				_box(view, x + stall[0], y - stall[2], 3, stall[2], tone)
				_box(view, x + stall[0] + stall[1] - 3, y - stall[2], 3, stall[2], tone)
				draw_colored_polygon(view * PackedVector2Array([Vector2(x + stall[0] - 7, y - stall[2] + 5), Vector2(x + stall[0] + 6, y - stall[2] - 12), Vector2(x + stall[0] + stall[1] - 6, y - stall[2] - 12), Vector2(x + stall[0] + stall[1] + 7, y - stall[2] + 5)]), tone)
				_box(view, x + stall[0] + 5, y - 13, stall[1] - 10, 13, tone)
			for jar: Array in [[-40, .3], [34, .36], [122, .32]]: _shape(view, "jarra", Vector2(x + jar[0], y), jar[1], tone)
			_palm(view, x - 128, y, .36, tone, 1)
			_palm(view, x + 128, y, .42, tone, 2)
		"caravanas":
			for tent: Array in [[-70, 52, 50], [14, 66, 66], [96, 44, 40]]:
				draw_colored_polygon(view * PackedVector2Array([Vector2(x + tent[0] - tent[1], y), Vector2(x + tent[0] - 6, y - tent[2]), Vector2(x + tent[0] + 6, y - tent[2]), Vector2(x + tent[0] + tent[1], y)]), tone)
				_box(view, x + tent[0] - 1, y - tent[2] - 10, 2, 12, tone)
			_palm(view, x - 136, y, .4, tone, 3)
			_palm(view, x + 148, y, .34, tone, 4)
		"observatorio":
			_box(view, x - 74, y - 34, 148, 34, tone)
			_box(view, x - 40, y - 92, 80, 60, tone)
			var dome := PackedVector2Array()
			for index in range(17): dome.append(view * Vector2(x - cos(PI * index / 16.0) * 44, y - 91 - sin(PI * index / 16.0) * 36))
			draw_colored_polygon(dome, tone)
			# A luneta que olha para fora da cúpula.
			draw_colored_polygon(view * PackedVector2Array([Vector2(x + 14, y - 108), Vector2(x + 58, y - 142), Vector2(x + 64, y - 134), Vector2(x + 22, y - 98)]), tone)
			_shape(view, "obelisco", Vector2(x - 104, y), .22, tone)
			_shape(view, "obelisco", Vector2(x + 104, y), .22, tone)
		"cisterna":
			for index in range(6): _box(view, x - 126 + index * 48, y - 62, 11, 62, tone)
			_box(view, x - 134, y - 72, 267, 13, tone)
			_shape(view, "jarra", Vector2(x - 88, y), .42, tone)
			_shape(view, "jarra", Vector2(x + 62, y), .36, tone)
			_palm(view, x + 150, y, .36, tone, 5)
		"cais":
			_shape(view, "portal", Vector2(x, y), .16, tone)
			_boat(view, x - 118, y + 2, .22, tone, 0)
			_boat(view, x + 126, y + 2, .26, tone, 1)
		"ilha":
			draw_colored_polygon(view * PackedVector2Array([Vector2(x - 150, y), Vector2(x - 92, y - 16), Vector2(x - 20, y - 26), Vector2(x + 62, y - 20), Vector2(x + 150, y)]), tone)
			_shape(view, "farol", Vector2(x + 30, y - 18), .32, tone)
			_palm(view, x - 62, y - 18, .38, tone, 6)
			_palm(view, x - 18, y - 24, .3, tone, 7)
			_boat(view, x - 158, y + 2, .2, tone, 1)
		"catacumbas":
			draw_colored_polygon(view * PackedVector2Array([Vector2(x - 170, y), Vector2(x - 132, y - 66), Vector2(x - 70, y - 104), Vector2(x - 26, y - 104), Vector2(x - 26, y)]), tone)
			draw_colored_polygon(view * PackedVector2Array([Vector2(x + 26, y), Vector2(x + 26, y - 104), Vector2(x + 84, y - 116), Vector2(x + 140, y - 58), Vector2(x + 172, y)]), tone)
			_box(view, x - 40, y - 118, 80, 18, tone)
			_box(view, x - 27, y - 101, 54, 26, tone)
