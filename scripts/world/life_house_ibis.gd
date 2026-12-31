extends Node2D

## O íbis da Casa da Vida, a ave de Thoth: a garça do Porto (birds_v1.png) com a cabeça, o pescoço
## e o bico repintados. Anda aos passinhos, para, olha; afasta-se de quem chega e voa para outro
## canto da Sala das Colunas se a assustam. Quem a move é life_house_life.gd.

const Layout = preload("res://scripts/world/port_layout.gd")
const Plan = preload("res://scripts/world/life_house_layout.gd")
const Threat = preload("res://scripts/world/fauna_threat.gd")
const SHEET := preload("res://assets/world/birds_v1.png")
const ROW := 3
const PIVOT := Vector2(16, 21)
const HOME := Vector2(12.6, 6.4)
## Onde ela anda, em tiles da Sala das Colunas.
const AREA := Rect2(3.4, .4, 11.4, 8.8)
const NEAR := {Threat.STILL: 40.0, Threat.WALK: 66.0, Threat.RUN: 104.0, Threat.ATTACK: 130.0}
const BLACK := Color("14151b")
const DARK := Color("2a2d36")

static var _sheet: ImageTexture

var state := "idle"
var goal := Vector2.ZERO
var pace := 20.0
var lift := 0.0
var spots: Array[Vector2] = []
var _from := Vector2.ZERO
var _time := 0.0
var _left := false
var _frame := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _sheet == null:
		_sheet = ImageTexture.create_from_image(_paint())


func _exit_tree() -> void:
	_sheet = null


## Repouso, olhar, dois passos e as três asas.
static func _paint() -> Image:
	var source := SHEET.get_image()
	if source.is_compressed():
		source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	var image := Image.create(32 * 7, 32, false, Image.FORMAT_RGBA8)
	for cell in range(7):
		var left := cell * 32
		image.blit_rect(source, Rect2i([0, 1, 0, 0, 2, 3, 4][cell] * 32, ROW * 32, 32, 32), Vector2i(left, 0))
		for x in range(32):
			for y in range(32):
				var tone := image.get_pixel(left + x, y)
				var head := (x >= 14 and y < 8) if cell < 4 else (x >= 20 and y > 16 and y < 23)
				if tone.a > .5 and head:
					image.set_pixel(left + x, y, BLACK if tone.v < .3 else DARK)
		if cell < 4:
			# A ponta do bico desce, curva.
			for bend in [Vector2i(24, 4), Vector2i(25, 4), Vector2i(25, 5), Vector2i(26, 6)]:
				image.set_pixelv(bend + Vector2i(left, 0), BLACK)
		if cell == 2 or cell == 3:
			# Uma perna de cada vez dobra e sai do chão.
			var leg := left + (16 if cell == 2 else 18)
			for y in range(18, 22):
				image.set_pixel(leg, y, Color.TRANSPARENT)
	return image


## O chão livre da sala, medido uma vez, com as peças já montadas.
func wake(game: Node) -> void:
	if not spots.is_empty():
		return
	var solids: Array = game.actors.get_children().filter(func(node): return node.has_method("blocks_ground_point") and Plan.has_point(Layout.unproject(node.global_position)))
	for x in range(int(AREA.size.x * 2)):
		for y in range(int(AREA.size.y * 2)):
			var at := Layout.iso(Plan.at(AREA.position + Vector2(x, y) * .5))
			if not solids.any(func(node): return node.global_position.distance_to(at) < 90.0 and node.blocks_ground_point(at, 9.0)):
				spots.append(at)


func advance(delta: float, hero: Node2D) -> void:
	_time -= delta
	if state != "fly":
		var level := Threat.level(hero)
		var gap := position - hero.global_position
		var distance := Vector2(gap.x, gap.y * 1.5).length()
		if distance < NEAR[level] and (level >= Threat.RUN or distance < 30.0 or not _leave(hero, 46.0, 40.0, 130.0)):
			_fly(hero)
	match state:
		"idle":
			_show(1 if fmod(maxf(_time, 0.0), 2.6) > 1.7 else 0)
			if _time <= 0.0 and not _leave(hero, 19.0, 24.0, 90.0):
				_time = 1.0
		"walk":
			position = position.move_toward(goal, pace * delta)
			_show(2 + int(-_time * pace / 7.0) % 2)
			if position.is_equal_approx(goal):
				state = "idle"
				_time = randf_range(2.0, 6.0)
		"fly":
			var done := clampf(-_time / maxf(.4, _from.distance_to(goal) / 170.0), 0.0, 1.0)
			position = _from.lerp(goal, done)
			lift = sin(done * PI) * 34.0
			_show(4 + int(-_time * 10.0) % 3)
			queue_redraw()
			if done >= 1.0:
				lift = 0.0
				state = "idle"
				_time = randf_range(2.5, 5.0)


## Escolhe um lugar a pé, em linha reta e sem se aproximar de Senu.
func _leave(hero: Node2D, speed: float, near: float, far: float) -> bool:
	if state == "walk" and speed <= pace:
		return true
	var away := position.distance_to(hero.global_position)
	var choices := spots.filter(func(spot: Vector2) -> bool:
		var way := spot.distance_to(position)
		return way > near and way < far and spot.distance_to(hero.global_position) > maxf(minf(away + 20.0, 160.0), 70.0) and _clear(spot))
	if choices.is_empty():
		return false
	goal = choices.pick_random()
	pace = speed
	state = "walk"
	_time = 0.0
	_left = goal.x < position.x
	return true


func _clear(spot: Vector2) -> bool:
	var steps := int(position.distance_to(spot) / 14.0) + 1
	for index in range(1, steps):
		var at := position.lerp(spot, float(index) / steps)
		if not spots.any(func(free: Vector2) -> bool: return absf(free.x - at.x) + absf(free.y - at.y) * 2.0 <= 17.0):
			return false
	return true


func _fly(hero: Node2D) -> void:
	var choices := spots.filter(func(spot: Vector2) -> bool: return spot.distance_to(hero.global_position) > 190.0)
	if choices.is_empty():
		return
	_from = position
	goal = choices.pick_random()
	_left = goal.x < position.x
	state = "fly"
	_time = 0.0


func _show(frame: int) -> void:
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, .5))
	draw_circle(Vector2(0, 1), 6.0 if lift <= 0.0 else 4.0, Color(.04, .03, .04, .28))
	draw_set_transform(Vector2(0, -roundf(lift)), 0, Vector2(-1 if _left else 1, 1))
	draw_texture_rect_region(_sheet, Rect2(-PIVOT, Vector2(32, 32)), Rect2(_frame * 32, 0, 32, 32))
	draw_set_transform(Vector2.ZERO)
