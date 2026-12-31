extends Node2D
## O chão da luta das Irmãs do Eco, abaixo dos atores: sinais dos golpes, pegadas da verdadeira e a
## sombra que corre de uma à outra na troca.
## Sinal CHEIO fere e enche da borda para o centro até o contato; CONTORNO só avisa.
## A COR diz a defesa (scripts/core/defense_tones.gd): dourado se apara, violeta só se desvia. O que só
## se desvia tem também o traço DUPLO, para quem não separa as duas cores.

const Data = preload("res://scripts/actors/gatekeeper_attack_data.gd")
const Echo = preload("res://scripts/actors/sister_echo.gd")
const Plan = preload("res://scripts/world/catacombs_layout.gd")
const Layout = preload("res://scripts/world/port_layout.gd")
const Defense = preload("res://scripts/core/defense_tones.gd")
const PRINT_LIFE := 4.0
const EDGE := Color(.04, .03, .07)
const THICK := 2.0
## O golpe do eco, que na 1ª metade vem depois na mesma cor: traço fino e fundo ralo, como o corpo dele.
const ECHO_THICK := 1.0
const ECHO_FILL := .5
## Distância entre os dois traços do que só se desvia.
const DOUBLE := 6.0

var sister: Node2D
## Pegadas: [lugar, direção no chão, quem, segundos de vida].
var prints: Array = []
## Sombra em corrida: [de, até, fração] ou vazio.
var runner: Array = []
var _side := 1


func _ready() -> void:
	z_index = -12
	set_process(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func on_floor(at: Vector2) -> bool:
	return Plan.room_at(Layout.unproject(at)) == "cata_tumba"


## Algum sinal à vista passa por este retângulo do mundo? `hurts`: só os que ferem.
func touches(area: Rect2, hurts := false) -> bool:
	if not is_instance_valid(sister) or sister.beats.is_empty():
		return false
	var box := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	for beat in sister.beats:
		if sister.clock >= beat["show"] and (beat["hurts"] or not hurts) and not Geometry2D.intersect_polygons(box, outline(beat)).is_empty():
			return true
	return false


## O contorno de um sinal, em pontos do mundo.
static func outline(beat: Dictionary) -> PackedVector2Array:
	var shape: Dictionary = beat["shape"]
	var way: Vector2 = beat["aim"]
	var flat := PackedVector2Array()
	match str(shape["kind"]):
		"line":
			var side := way.orthogonal() * float(shape["width"])
			var tip := way * (float(shape["reach"]) + 8.0)
			flat = PackedVector2Array([side, side + tip, tip - side, -side])
		"arc":
			var wide := deg_to_rad(float(shape["degrees"]))
			flat.append(Vector2.ZERO)
			for index in 9:
				flat.append(way.rotated((index / 8.0 - .5) * wide) * float(shape["reach"]))
		_:
			for index in 20:
				flat.append(Vector2.from_angle(index * TAU / 20.0) * float(shape.get("radius", shape.get("reach", 0.0))))
	for index in flat.size():
		flat[index] = beat["origin"] + Data.ground(flat[index])
	return flat


func wipe() -> void:
	settle()
	prints.clear()


func settle() -> void:
	runner = []
	queue_redraw()


func print_foot(at: Vector2, way: Vector2, who: String, life := PRINT_LIFE) -> void:
	_side = -_side
	set_process(true)
	prints.append([(at + Data.ground(way.orthogonal() * 3.0 * _side)).round(), way, who, life])


func _process(delta: float) -> void:
	for mark in prints:
		mark[3] -= delta
	prints = prints.filter(func(mark): return mark[3] > 0.0)
	queue_redraw()
	# Sem pegada no chão, nada roda aqui.
	set_process(not prints.is_empty())


func _draw() -> void:
	draw_set_transform(Vector2.ZERO)
	for mark in prints:
		var at: Vector2 = mark[0]
		var fade := clampf(mark[3] / 1.5, 0.0, 1.0)
		draw_rect(Rect2((at - Vector2(1, 1)).round(), Vector2(3, 2)), Color(.02, .02, .04, .62 * fade))
		draw_rect(Rect2((at + Data.ground(mark[1]) * 3.0 - Vector2(1, 0)).round(), Vector2(2, 1)), Color(Echo.TONES[mark[2]], .55 * fade))
	if not runner.is_empty():
		draw_set_transform((runner[0] as Vector2).lerp(runner[1], runner[2]).round(), 0, Vector2(1, .5))
		draw_circle(Vector2.ZERO, 14.0, Color(.01, .02, .04, .7))
	if sister != null:
		# Primeiro todos os fundos, depois todos os contornos: disco sobre disco, cada um com a sua borda.
		for rims: bool in [false, true]:
			for beat in sister.beats:
				if sister.clock >= beat["show"]:
					_sign(beat, sister.clock, rims)
	draw_set_transform(Vector2.ZERO)


func _flat(at: Vector2) -> void:
	draw_set_transform(at, 0, Vector2(1, Data.ISO_Y))


## A cor e o traço de um sinal: a defesa sai do golpe; a força, da ordem em que ele fere.
static func look_of(beat: Dictionary) -> Dictionary:
	var second: bool = beat["hurts"] and not beat["real"]
	return {"tone": Defense.of(beat["parry"]), "twice": not Defense.can_parry(beat["parry"]), "thick": ECHO_THICK if second else THICK, "fill": ECHO_FILL if second else 1.0}


func _sign(beat: Dictionary, now: float, rims: bool) -> void:
	var look := look_of(beat)
	var tone: Color = look["tone"]
	var twice: bool = look["twice"]
	var thick: float = look["thick"]
	var hurts: bool = beat["hurts"]
	var hit: float = beat["at"]
	var part := clampf(inverse_lerp(beat["show"], hit, now), 0.0, 1.0) if hit > beat["show"] else 1.0
	var after := clampf((now - hit) / maxf(.01, beat["until"] - hit), 0.0, 1.0) if now >= hit else 0.0
	var shape: Dictionary = beat["shape"]
	var turn: float = (beat["aim"] as Vector2).angle()
	var line := Color(tone, .95 * (1.0 - after) if hurts else .8)
	var fill := Color(tone, (.34 if now < hit else .72 * (1.0 - after)) * look["fill"])
	_flat(beat["origin"])
	match str(shape["kind"]):
		"arc":
			var wide := deg_to_rad(float(shape["degrees"]))
			var far := float(shape["reach"])
			if not rims:
				if hurts:
					_band(far, part, turn - wide * .5, turn + wide * .5, fill)
				return
			_rim(func(from, to): draw_arc(Vector2.ZERO, far, turn + (from - .5) * wide, turn + (to - .5) * wide, 8, line, thick), hurts, 14)
			for side: float in [-.5, .5]:
				var edge := Vector2.from_angle(turn + wide * side) * far
				_rim(func(from, to): draw_line(edge * from, edge * to, line, thick), hurts, 7)
		"disc":
			var far := float(shape["radius"])
			if not rims:
				if hurts:
					_band(far, part, 0.0, TAU, fill)
				return
			# Os discos do `nome` se tocam: um fio escuro por fora separa um do outro.
			draw_arc(Vector2.ZERO, far + 1.5, 0.0, TAU, 40, Color(EDGE, .8 * line.a), 1.5)
			_rim(func(from, to): draw_arc(Vector2.ZERO, far, from * TAU, to * TAU, 6, line, thick), hurts, 18)
			if twice:
				_rim(func(from, to): draw_arc(Vector2.ZERO, far - DOUBLE, from * TAU, to * TAU, 6, line, thick), hurts, 18)
		"line":
			var way := Vector2.from_angle(turn)
			var far := float(shape["reach"])
			var side := way.orthogonal() * float(shape["width"])
			if hurts and not rims:
				draw_colored_polygon(PackedVector2Array([side, side + way * far, way * far - side, -side]), Color(fill, fill.a * .4))
			for pick: float in [-1.0, 1.0]:
				if hurts and not rims and part > .02:
					draw_colored_polygon(PackedVector2Array([side * pick, side * pick + way * far, side * pick * (1.0 - part * .999) + way * far, side * pick * (1.0 - part * .999)]), fill)
				if not rims:
					continue
				_rim(func(from, to): draw_line(side * pick + way * far * from, side * pick + way * far * to, line, thick), hurts, 12)
				draw_line(side * pick + way * far, way * (far + 8.0), line, thick)
		"ring":
			if rims:
				_ring(shape, part, after, now - hit, hurts, tone, thick, twice)


## O `pranto`: aperta da borda até ela e dali volta como onda.
func _ring(shape: Dictionary, part: float, after: float, since: float, hurts: bool, tone: Color, thick: float, twice: bool) -> void:
	var far := float(shape["reach"])
	for edge: float in [far, far - DOUBLE] if twice else [far]:
		_rim(func(from, to): draw_arc(Vector2.ZERO, edge, from * TAU, to * TAU, 6, Color(tone, .8 * (1.0 - after)), thick), hurts, 40)
	if not hurts:
		return
	if since < 0.0:
		draw_arc(Vector2.ZERO, maxf(4.0, far * (1.0 - part)), 0, TAU, 64, Color(tone, .15 + .4 * part), 5.0)
		return
	var wide := float(shape["width"])
	var wave := maxf(wide * .5, far * clampf(since / float(shape["wave_seconds"]), 0.0, 1.0))
	draw_arc(Vector2.ZERO, wave, 0, TAU, 72, Color(tone, .8 * (1.0 - after * .5)), wide)
	draw_arc(Vector2.ZERO, wave + wide * .5, 0, TAU, 72, Color(tone.lightened(.6), .8 * (1.0 - after)), 1.0)


## Um fundo leve, que já diz "este fere", e a faixa que cresce da borda para o centro.
func _band(far: float, part: float, from: float, to: float, tone: Color) -> void:
	draw_arc(Vector2.ZERO, far * .5, from, to, 40, Color(tone, tone.a * .4), far)
	var wide := far * part
	if wide > .5:
		draw_arc(Vector2.ZERO, far - wide * .5, from, to, 40, tone, wide)


## Contorno inteiro no sinal que fere; tracejado no que só avisa.
func _rim(piece: Callable, whole: bool, dashes: int) -> void:
	for index in dashes:
		piece.call(float(index) / dashes, (index + (1.0 if whole else .5)) / dashes)
