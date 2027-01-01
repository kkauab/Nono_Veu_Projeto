extends Node2D
## Um sinal escrito pelo Escriba sem rosto: tinta acesa que voa rente ao chão. Dourado, então se
## apara; aparado, muda de dono e volta a quem o escreveu. Parede, coluna e estante o apagam.

const Defense = preload("res://scripts/core/defense_tones.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const GROUP := "ink_signs"
const DAMAGE := 12
const SPEED := 150.0
const RETURN_SPEED := 1.4
const RETURN_DAMAGE := 24
const PRECISE_DAMAGE := 36
const TOUCH := 11.0
const RANGE := 330.0
const HEIGHT := 19.0
const INK := Color("17131f")
## Devolvido, é palavra de Senu: a cor da magia dele, nunca a de um aviso.
const RETURNED := Color("9fd8ff")
## Três sinais de escrita, em pixels: a boca, a água e o junco.
const SHAPES := [
	["..#####..", ".#.....#.", "#.......#", ".#.....#.", "..#####.."],
	["#...#...#", "##.###.##", ".###.###.", "..#...#..", "#...#...#", ".#.#.#.#.", "..#...#.."],
	["..###", ".####", ".###.", ".###.", "..#..", "..#..", "..#..", ".###."],
]

var writer: Node2D
var target: Node2D
var direction := Vector2.RIGHT      ## métrica (y / 0,70)
var shape := 0
var returned := false
var damage := DAMAGE
## Contrato de quem ataca: player.receive_attack consulta e o nó Verdade da árvore fere.
var dead := false
## Não esbarra em nada sólido (ink_shroud.gd).
var ghostly := false
var _travelled := 0.0
var _trail: Array[Vector2] = []
var _passed := 0.0
var _fading := -1.0
var _time := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _fading >= 0.0:
		_fading += delta
		if _fading > .28:
			queue_free()
		return
	_passed = maxf(0.0, _passed - delta)
	if returned:
		if not is_instance_valid(writer) or writer.dead:
			fade()
			return
		direction = _metric(writer.global_position - global_position).normalized()
	var step := SPEED * (RETURN_SPEED if returned else 1.0) * delta
	var to := global_position + Vector2(direction.x, direction.y * .70) * step
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, to, 1))
	if not hit.is_empty() and not ghostly:
		global_position = hit["position"]
		Sfx.play(self, "hit_light", global_position, -14.0, .7)
		fade()
		return
	var from := global_position
	_trail.append(from)
	if _trail.size() > 7:
		_trail.pop_front()
	global_position = to
	_travelled += step
	if returned:
		if _metric(writer.global_position - to).length() < TOUCH:
			writer.sign_returned(damage, from)
			fade()
		return
	if is_instance_valid(target) and not target.dead and _passed <= 0.0 and _near(from, to) < TOUCH:
		match target.receive_attack(DAMAGE, from, self, true):
			SenuPlayer.AttackResult.HIT:
				fade()
			SenuPlayer.AttackResult.EVADED:
				# Atravessa a esquiva inteira: um sinal nunca fere quem já se desviou dele.
				_passed = INF
	if _travelled > RANGE:
		fade()


## Chamado por player.receive_attack no aparo.
func on_parried(precise: bool) -> void:
	returned = true
	damage = PRECISE_DAMAGE if precise else RETURN_DAMAGE
	_trail.clear()
	_travelled = 0.0


## O que a árvore de Senu devolve no aparo fere quem escreveu, não a tinta.
func receive_hit(amount: int, from_position: Vector2, stagger: bool = false) -> void:
	if is_instance_valid(writer) and not writer.dead:
		writer.receive_hit(amount, from_position, stagger)


func fade() -> void:
	if _fading < 0.0:
		_fading = 0.0
		dead = true


func _near(from: Vector2, to: Vector2) -> float:
	var at := _metric(target.global_position)
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, _metric(from), _metric(to)))


func _metric(vector: Vector2) -> Vector2:
	return Vector2(vector.x, vector.y / .70)


func _draw() -> void:
	var tone := RETURNED if returned else Defense.PARRY
	var up := Vector2(0, -HEIGHT)
	if _fading >= 0.0:
		# A tinta se desfaz em gotas.
		var age := _fading / .28
		for drop in 7:
			var way := Vector2.from_angle(TAU * drop / 7.0 + .4) * Vector2(3.0 + 12.0 * age, 2.0 + 7.0 * age)
			draw_rect(Rect2((up * (1.0 - age * age) + way).round(), Vector2(2, 2)), Color(tone if drop % 2 else INK, 1.0 - age))
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, .45))
	draw_circle(Vector2.ZERO, 8.0, Color(tone, .13 + .05 * sin(_time * 12.0)))
	draw_circle(Vector2.ZERO, 5.0, Color(0, 0, 0, .30))
	draw_set_transform(Vector2.ZERO)
	for index in _trail.size():
		var age := float(index + 1) / _trail.size()
		var at := (_trail[index] - global_position + up + Vector2(0, sin(index * 1.9 + _time * 9.0) * 1.5)).round()
		draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2) if index % 2 else Vector2(3, 2)), Color(INK if index % 3 == 0 else tone, .55 * age))
	draw_glyph(self, shape, up + Vector2(0, roundf(sin(_time * 7.0))), tone, 1.0)


## O sinal com contorno de tinta. `written` de 0 a 1 mostra os traços na ordem da escrita.
static func draw_glyph(canvas: CanvasItem, which: int, at: Vector2, tone: Color, written: float, alpha := 1.0) -> void:
	var rows: Array = SHAPES[which % SHAPES.size()]
	var size := Vector2(rows[0].length(), rows.size())
	var cells := []
	for x in int(size.x):
		for y in int(size.y):
			if rows[y][x] == "#":
				cells.append(Vector2(x, y))
	cells.resize(ceili(cells.size() * clampf(written, 0.0, 1.0)))
	var corner := (at - size * .5).round()
	for cell: Vector2 in cells:
		canvas.draw_rect(Rect2(corner + cell - Vector2.ONE, Vector2(3, 3)), Color(INK, .85 * alpha))
	for cell: Vector2 in cells:
		canvas.draw_rect(Rect2(corner + cell, Vector2.ONE), Color(tone.lightened(.45) if int(cell.x + cell.y) % 3 == 0 else tone, alpha))
