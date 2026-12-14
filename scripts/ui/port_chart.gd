extends Control
## Carta das Margens em tela cheia (13/12/2026).
## Um pergaminho desdobrado fora do caderno: zoom com a roda, arrastar para
## mover, Espaço centraliza em Senu. Mostra só o que Senu já pisou (e, com o
## mapa da loja, contornos tracejados). Sem porcentagem e sem pistas.

const Layout = preload("res://scripts/world/port_layout.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const INK := Color("30291e")
const FADED := Color("766248")
const SEAL := Color("6f3322")
const PAPER := Color("dcc8a0")
const SHEET := Rect2(36, 24, 888, 492)
const VIEW := Rect2(60, 70, 840, 410)
const UNFOLD := .42
const MAX_ZOOM := 1.2

var hud: Control
var game: Node2D
var rooms: Array[Dictionary] = []
var hinted: Array[Dictionary] = []
var zoom := .2
var center := Vector2.ZERO
var view: Control
var _close: Button
var _factor := 1.0
var _time := 0.0
var _dragging := false
var _drag_from := Vector2.ZERO
var _drag_center := Vector2.ZERO
var _bounds := Rect2()
var _min_zoom := .05

func configure(owner_hud: Control) -> void:
	hud = owner_hud
	game = hud.game
	_factor = hud._factor
	name = "PortChart"
	position = hud._offset
	size = Vector2(960, 540) * _factor
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	var data: Dictionary = game.store.data
	for room in Layout.ROOMS:
		if room["id"] in data["visited"] or room["id"] == game.current_room: rooms.append(room)
		elif Shop.reveals_map(data) and room["id"] not in Shop.MAP_HIDDEN: hinted.append(room)
	_bounds = Rect2(_hero(), Vector2.ZERO)
	for room in rooms + hinted:
		for corner in _shape(room): _bounds = _bounds.expand(corner)
	# Começa vendo o Porto inteiro, um pouco aproximado, com Senu ao centro.
	var fit := minf(VIEW.size.x / maxf(_bounds.size.x, 1), VIEW.size.y / maxf(_bounds.size.y, 1)) * .92
	_min_zoom = minf(fit, .3)
	zoom = clampf(fit * 1.5, _min_zoom, .45)
	center = _hero()
	_clamp_center()
	view = Control.new()
	view.name = "ChartView"
	view.position = VIEW.position * _factor
	view.size = VIEW.size * _factor
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.focus_mode = Control.FOCUS_ALL
	view.draw.connect(_draw_view)
	view.gui_input.connect(_view_input)
	add_child(view)
	var close := Button.new()
	close.name = "ChartClose"
	close.text = "Esc  ·  Dobrar a carta"
	close.position = Vector2(724, 34) * _factor
	close.size = Vector2(176, 26) * _factor
	close.add_theme_font_override("font", hud.title_font)
	close.add_theme_font_size_override("font_size", roundi(12 * _factor))
	for state in ["normal", "hover", "pressed", "focus"]: close.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	close.add_theme_color_override("font_color", FADED)
	close.add_theme_color_override("font_hover_color", SEAL)
	close.add_theme_color_override("font_focus_color", SEAL)
	close.pressed.connect(hud._back)
	add_child(close)
	_close = close
	view.grab_focus.call_deferred()

func _process(delta: float) -> void:
	_time += delta
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): pan.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): pan.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): pan.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): pan.y += 1
	if pan != Vector2.ZERO:
		center += pan.normalized() * 320 * delta / zoom
		_clamp_center()
	queue_redraw()
	view.queue_redraw()

func _hero() -> Vector2:
	return game.call("map_position") if game.has_method("map_position") else game.player.position

func _shape(room: Dictionary) -> PackedVector2Array:
	var result := PackedVector2Array()
	if room.has("outline"):
		for point in room["outline"]: result.append(Layout.iso(point))
	else:
		var rect: Rect2i = room["rect"]
		var start := Vector2(rect.position) - Vector2(.5, .5)
		var end := Vector2(rect.end) - Vector2(.5, .5)
		for point in [start, Vector2(end.x, start.y), end, Vector2(start.x, end.y)]: result.append(Layout.iso(point))
	return result

func _room_center(room: Dictionary) -> Vector2:
	var rect: Rect2i = room["rect"]
	return Layout.iso(Vector2(rect.position) + (Vector2(rect.size) - Vector2.ONE) * .5)

## Mundo → coordenadas lógicas da área da carta (antes da escala da janela).
func _to_view(point: Vector2) -> Vector2:
	return VIEW.size * .5 + (point - center) * zoom

func _clamp_center() -> void:
	var margin := VIEW.size * .35 / zoom
	center.x = clampf(center.x, _bounds.position.x - margin.x * .2, _bounds.end.x + margin.x * .2)
	center.y = clampf(center.y, _bounds.position.y - margin.y * .2, _bounds.end.y + margin.y * .2)

func center_on_senu() -> void:
	center = _hero()
	_clamp_center()

func zoom_at(factor: float, logical_point: Vector2) -> void:
	var before := center + (logical_point - VIEW.size * .5) / zoom
	zoom = clampf(zoom * factor, _min_zoom, MAX_ZOOM)
	center = before - (logical_point - VIEW.size * .5) / zoom
	_clamp_center()

func _view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var local: Vector2 = event.position / _factor
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_at(1.15, local)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_at(1 / 1.15, local)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_drag_from = local
			_drag_center = center
		view.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		center = _drag_center - (event.position / _factor - _drag_from) / zoom
		_clamp_center()
		view.accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER:
				center_on_senu()
				view.accept_event()
			KEY_EQUAL, KEY_KP_ADD, KEY_PLUS:
				zoom_at(1.25, VIEW.size * .5)
				view.accept_event()
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_at(1 / 1.25, VIEW.size * .5)
				view.accept_event()

func _unfold() -> float:
	var t := clampf(_time / UNFOLD, 0, 1)
	return 1.0 - pow(1.0 - t, 3)

## O pergaminho, as dobras e a moldura. O conteúdo da carta fica em ChartView.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)
	draw_rect(Rect2(0, 0, 960, 540), Color(.02, .04, .05, .84))
	var open := _unfold()
	# Desdobra em três painéis a partir do centro.
	var width := SHEET.size.x * lerpf(1.0 / 3.0, 1.0, open)
	var sheet := Rect2(480 - width * .5, SHEET.position.y + 10 * (1 - open), width, SHEET.size.y - 20 * (1 - open))
	draw_rect(sheet.grow(5), Color(0, 0, 0, .35))
	draw_rect(sheet, PAPER)
	# Bordas manchadas pelo tempo.
	for ring in range(12):
		draw_rect(sheet.grow(-ring * 2.5), Color("8a6a3e", .045), false, 2.5)
	# Dobras: dois vincos verticais e um horizontal, claro e escuro lado a lado.
	for i in [1, 2]:
		var x: float = sheet.position.x + sheet.size.x * i / 3.0
		draw_line(Vector2(x, sheet.position.y), Vector2(x, sheet.end.y), Color("6b4f2c", .22 + .2 * (1 - open)), 1)
		draw_line(Vector2(x + 1, sheet.position.y), Vector2(x + 1, sheet.end.y), Color(1, .97, .88, .25), 1)
		if open < 1:
			var fold := Rect2(x - 40 * (1 - open), sheet.position.y, 80 * (1 - open), sheet.size.y)
			draw_rect(fold, Color(.25, .17, .08, .18 * (1 - open)))
	var mid := sheet.position.y + sheet.size.y * .5
	draw_line(Vector2(sheet.position.x, mid), Vector2(sheet.end.x, mid), Color("6b4f2c", .16), 1)
	draw_line(Vector2(sheet.position.x, mid + 1), Vector2(sheet.end.x, mid + 1), Color(1, .97, .88, .2), 1)
	draw_rect(sheet, Color(INK, .7), false, 1.5)
	view.modulate.a = clampf((open - .93) / .07, 0, 1)
	_close.modulate.a = view.modulate.a
	if view.modulate.a <= 0: return
	var ink := Color(INK, view.modulate.a)
	draw_rect(VIEW.grow(3), Color(INK, .55 * view.modulate.a), false, 1)
	draw_rect(VIEW.grow(6), Color(INK, .25 * view.modulate.a), false, 1)
	_string("Carta das Margens", Vector2(64, 54), 20, ink)
	_string("Porto dos Esquecidos", Vector2(258, 53), 12, Color(FADED, view.modulate.a))
	_string("Roda: aproximar   ·   Arrastar ou WASD: mover   ·   Espaço: voltar a Senu", Vector2(64, 502), 11, Color(FADED, view.modulate.a))

func _string(text: String, at: Vector2, size_px: int, color: Color, chosen_font: Font = null) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_string(chosen_font if chosen_font != null else hud.title_font, (at * _factor).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size_px * _factor), color)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)

func _view_string(text: String, at: Vector2, size_px: int, color: Color) -> void:
	view.draw_set_transform(Vector2.ZERO)
	view.draw_string(hud.title_font, (at * _factor).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size_px * _factor), color)
	view.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)

func _text_width(text: String, size_px: int) -> float:
	return hud.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size_px * _factor)).x / _factor

func _draw_view() -> void:
	view.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)
	var shapes: Array[PackedVector2Array] = []
	for room in rooms + hinted:
		var outline := PackedVector2Array()
		for point in _shape(room): outline.append(_to_view(point))
		shapes.append(outline)
	# Mar: ondas de tinta presas ao mundo, para acompanhar o arrasto.
	var spacing := 150.0
	var step := spacing * zoom
	if step >= 18:
		var first := (center - VIEW.size * .5 / zoom) / spacing
		for row in range(int(floor(first.y)) - 1, int(floor(first.y)) + int(VIEW.size.y / step) + 3):
			for column in range(int(floor(first.x)) - 1, int(floor(first.x)) + int(VIEW.size.x / step) + 3):
				var at := _to_view(Vector2(column + (.5 if row % 2 else 0.0), row) * spacing)
				var dry := false
				for shape in shapes:
					if Geometry2D.is_point_in_polygon(at, shape):
						dry = true
						break
				if dry: continue
				view.draw_arc(at + Vector2(-3, 0), 3, PI * 1.1, PI * 1.9, 6, Color(FADED, .3), 1)
				view.draw_arc(at + Vector2(3, 0), 3, PI * 1.1, PI * 1.9, 6, Color(FADED, .3), 1)
	for index in range(hinted.size()):
		var outline: PackedVector2Array = shapes[rooms.size() + index]
		outline.append(outline[0])
		for k in range(outline.size() - 1): view.draw_dashed_line(outline[k], outline[k + 1], Color(FADED, .5), 1, 4)
	var visited := {}
	for room in rooms: visited[room["id"]] = room
	for link in Layout.ROOM_LINKS:
		if not visited.has(link[0]) or not visited.has(link[1]): continue
		if link.size() > 2 and not game.store.data["flags"].get(link[2], false): continue
		view.draw_line(_to_view(_room_center(visited[link[0]])), _to_view(_room_center(visited[link[1]])), Color(FADED, .5), 2)
	var order := range(rooms.size())
	order.sort_custom(func(a, b): return _room_center(rooms[a]).y < _room_center(rooms[b]).y)
	for index in order:
		var room: Dictionary = rooms[index]
		var outline: PackedVector2Array = shapes[index]
		var here: bool = room["id"] == game.current_room
		var color: Color = Color("d6bf92").lerp(room["color"], .16)
		if here: color = color.lerp(Color("c08a5a"), .3)
		view.draw_colored_polygon(outline, color)
		_hatch(outline)
		var low := outline.duplicate()
		for k in range(low.size()): low[k] += Vector2(0, 2)
		low.append(low[0])
		view.draw_polyline(low, Color(INK, .18), 2)
		var closed := outline.duplicate()
		closed.append(closed[0])
		view.draw_polyline(closed, SEAL if here else Color(INK, .6), 1.5 if here else 1)
	# Nomes à mão: o nome inteiro quando cabe no lugar; senão, só o número.
	for index in order:
		var room: Dictionary = rooms[index]
		var at := _to_view(_room_center(room))
		var shape: PackedVector2Array = shapes[index]
		var span := 0.0
		for point in shape: span = maxf(span, absf(point.x - at.x))
		var label: String = room.get("label", room["name"])
		var size_px := 12 if zoom >= .3 else 11
		var width := _text_width(label, size_px)
		# Se Senu está sobre o nome, o nome sobe para não ficar embaixo do losango.
		if at.distance_to(_to_view(_hero())) < 16: at.y -= 16
		if width < span * 1.6:
			_view_string(label, at + Vector2(-width * .5, 4), size_px, INK)
		else:
			var number := str(Layout.ROOMS.find(room) + 1)
			_view_string(number, at + Vector2(-_text_width(number, 10) * .5, 4), 10, Color(INK, .75))
	_compass(VIEW.size - Vector2(30, 34))
	var hero := _to_view(_hero())
	var pulse := .5 + .5 * sin(_time * 3.2)
	view.draw_arc(hero, 9 + 4 * pulse, 0, TAU, 24, Color(SEAL, .45 * (1 - pulse) + .15), 1.5)
	var marker := PackedVector2Array([hero + Vector2(0, -7), hero + Vector2(6, 0), hero + Vector2(0, 7), hero + Vector2(-6, 0)])
	view.draw_colored_polygon(marker, Color("f2e2bc"))
	marker.append(marker[0])
	view.draw_polyline(marker, SEAL, 1.5)

func _compass(at: Vector2) -> void:
	var ink := Color(INK, .6)
	for index in range(8):
		var direction := Vector2.UP.rotated(index * PI * .25)
		var length := 18.0 if index % 2 == 0 else 9.0
		var side := direction.rotated(PI * .5) * (3.5 if index % 2 == 0 else 2.0)
		view.draw_colored_polygon(PackedVector2Array([at + direction * length, at + side, at - side]), ink if index == 0 else Color(FADED, .5))
	view.draw_arc(at, 7, 0, TAU, 24, ink, 1)
	view.draw_arc(at, 22, 0, TAU, 40, Color(FADED, .35), 1)
	_view_string("N", at + Vector2(-3.5, -24), 10, ink)

## Hachura de pena dentro de cada lugar, no sentido do eixo isométrico.
func _hatch(outline: PackedVector2Array) -> void:
	var box := Rect2(outline[0], Vector2.ZERO)
	for point in outline: box = box.expand(point)
	var direction := Vector2(2, 1).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var spacing := 9.0
	var reach := box.size.length()
	var origin := box.get_center()
	var lines := int(reach / spacing)
	for index in range(-lines, lines + 1):
		var base := origin + normal * index * spacing
		var line := PackedVector2Array([base - direction * reach, base + direction * reach])
		for piece in Geometry2D.intersect_polyline_with_polygon(line, outline):
			if piece.size() >= 2: view.draw_line(piece[0], piece[piece.size() - 1], Color(INK, .07), 1)
