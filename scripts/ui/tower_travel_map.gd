extends Control
## O mapa da viagem (28/12/2026): o rolo de papiro e o esboço do Senu (port_chart.gd,
## notebook_sketch_map.gd) abertos à direita do menu da torre. O laço vermelho marca onde ele
## está; a rota corre a tinta até a torre marcada na lista e termina num X, como no aviso
## "Mapa atualizado" (map_notice.gd). Desenho no design de 1920 × 1080 (notebook_ink.gd).

const Layout = preload("res://scripts/world/port_layout.gd")
const Travel = preload("res://scripts/world/tower_travel.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const Sketch = preload("res://scripts/ui/notebook_sketch_map.gd")
const FRAME := preload("res://assets/ui/caderno_v2/rolo_moldura.png")
const FRAME_SCALE := 3.0
## O rolo cortado no meio, na mesma escala da carta: as varetas e as bordas ficam inteiras.
const ROLL := Rect2(1050, 150, 822, 780)
const VIEW := Rect2(1146, 214, 630, 652)
const SCALE := 6.4
const UNFOLD := .35
const ROUTE := .5

var panel: Control
var sketch: RefCounted
var view: Control
var _time := 0.0
var _route := 0.0
var _tower := ""
var _factor := 0.0

func configure(owner_panel: Control) -> void:
	panel = owner_panel
	name = "TravelMap"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var game: Node = panel.game
	sketch = Sketch.new()
	sketch.known = Layout.ROOMS.map(func(room): return str(room["id"])).filter(func(id): return id in game.store.data["visited"] or id == game.current_room)
	sketch.current = str(game.current_room)
	sketch.size = VIEW.size
	sketch.scale = SCALE
	sketch.hero = Sketch.hero_on_map(game)
	sketch.center = sketch.hero
	sketch.clamp_center()
	view = Control.new()
	view.name = "TravelMapView"
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.draw.connect(_draw_view)
	add_child(view)
	_place()

func _place() -> void:
	var hud: Control = panel.hud
	if is_equal_approx(_factor, hud._factor) and position == hud._offset: return
	_factor = hud._factor
	position = hud._offset
	size = Vector2(960, 540) * _factor
	view.position = VIEW.position * .5 * _factor
	view.size = VIEW.size * .5 * _factor

## Ponto da torre em (u, v) do esboço.
static func tower_point(id: String) -> Vector2:
	return Sketch.tile_to_map(Travel.tile_of(id) + Vector2(.5, .5))

func _process(delta: float) -> void:
	_time += delta
	_place()
	var chosen: String = panel.chosen_tower()
	if chosen != _tower:
		_tower = chosen
		_route = 0.0
		sketch.selected = Travel.room_of(chosen) if chosen != "" else ""
	_route = minf(1.0, _route + delta / ROUTE)
	# A vista desliza para caber a partida e o destino.
	var goal: Vector2 = sketch.hero if _tower == "" else sketch.hero.lerp(tower_point(_tower), .62)
	sketch.center = sketch.center.lerp(goal, 1.0 - exp(-delta * 7.0))
	sketch.clamp_center()
	queue_redraw()
	view.queue_redraw()

func _draw() -> void:
	var open := 1.0 - pow(1.0 - clampf(_time / UNFOLD, 0, 1), 3)
	view.modulate.a = clampf((open - .85) / .15, 0, 1)
	Ink.begin(self, _factor)
	var width := ROLL.size.x * lerpf(.16, 1.0, open)
	var shown := Rect2(ROLL.get_center().x - width * .5, ROLL.position.y, width, ROLL.size.y)
	var half := shown.size * .5
	var cut := half / FRAME_SCALE
	var full := FRAME.get_size()
	for column in range(2):
		for row in range(2):
			draw_texture_rect_region(FRAME, Rect2(shown.position + half * Vector2(column, row), half),
				Rect2(Vector2((full.x - cut.x) * column, (full.y - cut.y) * row), cut))

func _draw_view() -> void:
	Ink.begin(view, _factor)
	sketch.draw(view, _factor)
	if _tower == "": return
	var from: Vector2 = sketch.to_view(sketch.hero)
	var to: Vector2 = sketch.to_view(tower_point(_tower))
	var bend := (to - from).orthogonal() * .12
	var points := PackedVector2Array()
	for step in range(33):
		var t := step / 32.0
		if t > _route and points.size() > 1: break
		points.append(from.lerp(to, t) + bend * sin(t * PI))
	# Tracejado, como a rota do aviso do mapa.
	for index in range(0, points.size() - 1, 2): view.draw_line(points[index], points[index + 1], Sketch.RED, 3.0, true)
	if _route >= 1.0:
		for arm in [Vector2(9, 9), Vector2(9, -9)]: view.draw_line(to - arm, to + arm, Sketch.RED, 4.0, true)
