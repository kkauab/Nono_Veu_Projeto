extends Control
## The chart uses the actual explored room geometry. Representative landmarks
## come from the game's atlas, so there is no invented decorative map topology.
const Layout = preload("res://scripts/world/port_layout.gd")
const Art = preload("res://scripts/world/port_art.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const INK := Color("30291e")
const FADED := Color("766248")
const CHART := Rect2(518, 104, 330, 318)
const SEAL := Color("6f3322")
## Ilhas ficam fora da carta do Porto e aparecem como setas na borda,
## a menos que Senu esteja numa delas ou uma delas esteja escolhida.
const ISLES := ["isle", "ibis", "wreck"]
var book: Control
var selected_id := ""
var rooms: Array[Dictionary] = []
var _details: Control
var _rows: Dictionary = {}
var _factor := 1.0
var _bounds := Rect2()
var _scale := 1.0
var _origin := Vector2.ZERO
var _centers := {}
var _hinted: Array[Dictionary] = []
var _islands_in_chart := false

func configure(owner_book: Control) -> void:
	book = owner_book
	_factor = book._ui_scale
	name = "NotebookMapPage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(960, 540) * _factor
	var data: Dictionary = book.game.store.data
	for room in Layout.ROOMS:
		if room["id"] in data["visited"] or room["id"] == book.game.current_room:
			rooms.append(room)
		elif Shop.reveals_map(data) and room["id"] not in Shop.MAP_HIDDEN:
			_hinted.append(room)
	book._label(self, "Memórias do Porto", Rect2(155, 82, 292, 43), 24, INK)
	book._label(self, "Lugares recordados e caminhos descobertos.", Rect2(155, 128, 292, 43), 12, FADED)
	book._label(self, "CARTA DAS MARGENS", Rect2(523, 80, 310, 22), 12, FADED)
	var unfold: Button = book._button(self, "Desdobrar a carta", Rect2(705, 76, 140, 24), func(): book.hud.show_overlay("chart"))
	unfold.name = "NotebookUnfoldChart"
	unfold.add_theme_font_size_override("font_size", roundi(11 * _factor))
	if rooms.is_empty():
		book._label(self, "Explore o Porto para registrar suas margens.", Rect2(155, 199, 292, 90), 20, INK)
		return
	var scroll := ScrollContainer.new()
	scroll.name = "NotebookRooms"
	scroll.position = Vector2(155, 181) * _factor
	scroll.size = Vector2(292, 158) * _factor
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	book._theme_scroll(scroll)
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", roundi(3 * _factor))
	scroll.add_child(list)
	for room in rooms:
		var id: String = room["id"]
		var index := Layout.ROOMS.find(room) + 1
		var row := Button.new()
		row.custom_minimum_size = Vector2(276, 38) * _factor
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.text = "%02d  %s" % [index, room.get("label", room["name"])]
		row.tooltip_text = str(room["name"])
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_override("font", book.hud.title_font)
		row.add_theme_font_size_override("font_size", roundi(14 * _factor))
		row.add_theme_color_override("font_color", INK)
		row.add_theme_color_override("font_hover_color", INK)
		row.pressed.connect(func(): select_room(id))
		row.focus_entered.connect(func(): select_room(id))
		row.name = "Room_" + id
		list.add_child(row)
		_rows[id] = row
	_details = Control.new()
	_details.name = "SelectedRoom"
	add_child(_details)
	selected_id = str(book.hud.get("_book_map_selected"))
	if not _rows.has(selected_id): selected_id = rooms[0]["id"]
	select_room(selected_id)
	book._label(self, "◆ Senu    ● escolhido    ┄ sabido, não visitado", Rect2(523, 434, 309, 22), 11, FADED)
	_measure()
	queue_redraw()

func select_room(id: String) -> void:
	if not _rows.has(id): return
	selected_id = id
	book.hud.set("_book_map_selected", id)
	for key in _rows:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(.48, .33, .14, .16) if key == id else Color(0, 0, 0, 0)
		style.border_color = Color("6f3322") if key == id else Color(.35, .25, .1, .32)
		style.border_width_left = 3 if key == id else 0
		style.border_width_bottom = 1
		for state in ["normal", "hover", "pressed", "focus"]: _rows[key].add_theme_stylebox_override(state, style)
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	for room in rooms:
		if room["id"] != id: continue
		book._label(_details, room["name"], Rect2(155, 356, 292, 54), 19, INK)
		var current: bool = id == book.game.current_room
		book._label(_details, "Você está aqui." if current else "Uma margem já explorada por Senu.", Rect2(155, 417, 292, 38), 14, FADED)
	_measure()
	queue_redraw()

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

func _hero() -> Vector2:
	return book.game.call("map_position") if book.game.has_method("map_position") else book.game.player.position

func _measure() -> void:
	if book == null or rooms.is_empty(): return
	var here := str(book.game.current_room)
	_islands_in_chart = here in ISLES or selected_id in ISLES or book.game.get("at_sea") == true
	var hero := _hero()
	_bounds = Rect2(hero - Vector2.ONE, Vector2.ONE * 2) if _islands_in_chart or here not in ISLES else Rect2()
	var first := _bounds.size == Vector2.ZERO
	for room in rooms + _hinted:
		if room["id"] in ISLES and not _islands_in_chart: continue
		for corner in _shape(room):
			if first:
				_bounds = Rect2(corner, Vector2.ZERO)
				first = false
			else: _bounds = _bounds.expand(corner)
	_scale = minf((CHART.size.x - 24) / maxf(_bounds.size.x, 1), (CHART.size.y - 24) / maxf(_bounds.size.y, 1))
	_origin = CHART.get_center() - _bounds.get_center() * _scale
	_centers.clear()
	for room in rooms:
		var rect: Rect2i = room["rect"]
		_centers[room["id"]] = _origin + Layout.iso(Vector2(rect.position) + (Vector2(rect.size) - Vector2.ONE) * .5) * _scale

func _outline(room: Dictionary) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for point in _shape(room): outline.append(_origin + point * _scale)
	return outline

func _visible_room(room: Dictionary) -> bool:
	return _islands_in_chart or room["id"] not in ISLES

func _draw() -> void:
	if book == null or rooms.is_empty() or _centers.is_empty(): return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)
	var shapes: Array[PackedVector2Array] = []
	for room in rooms + _hinted:
		if _visible_room(room): shapes.append(_outline(room))
	# Água: pequenas ondas de tinta onde não há terra registrada.
	for row in range(11):
		for column in range(9):
			var at := CHART.position + Vector2(18 + column * 38 + (19 if row % 2 else 0), 16 + row * 28)
			if at.x > CHART.end.x - 12: continue
			var dry := false
			for shape in shapes:
				if Geometry2D.is_point_in_polygon(at, shape): dry = true
			if dry: continue
			draw_arc(at + Vector2(-3, 0), 3, PI * 1.1, PI * 1.9, 6, Color(FADED, .28), 1)
			draw_arc(at + Vector2(3, 0), 3, PI * 1.1, PI * 1.9, 6, Color(FADED, .28), 1)
	# Lugares sabidos (mapa comprado), ainda não visitados: só o contorno tracejado.
	for room in _hinted:
		if not _visible_room(room): continue
		var outline := _outline(room)
		outline.append(outline[0])
		for index in range(outline.size() - 1):
			draw_dashed_line(outline[index], outline[index + 1], Color(FADED, .45), 1, 3)
	for link in Layout.ROOM_LINKS:
		if not _centers.has(link[0]) or not _centers.has(link[1]): continue
		if link.size() > 2 and not book.game.store.data["flags"].get(link[2], false): continue
		draw_line(_centers[link[0]], _centers[link[1]], Color(FADED, .5), 2)
	var ordered := rooms.filter(func(room): return _visible_room(room))
	ordered.sort_custom(func(a, b): return _centers[a["id"]].y < _centers[b["id"]].y)
	for room in ordered:
		var outline := _outline(room)
		var chosen: bool = room["id"] == selected_id
		# Aguada de tinta: o tom do lugar entra só de leve; o escolhido ganha lacre.
		var color: Color = Color("d6bf92").lerp(room["color"], .16)
		if chosen: color = color.lerp(Color("b0643f"), .4)
		draw_colored_polygon(outline, Color(color, .92))
		# Sombra de relevo na borda de baixo, como terra desenhada a pena.
		var low := outline.duplicate()
		for index in range(low.size()): low[index] += Vector2(0, 2)
		low.append(low[0])
		draw_polyline(low, Color(INK, .18), 2)
		outline.append(outline[0])
		draw_polyline(outline, SEAL if chosen else Color(INK, .6), 1.5 if chosen else 1)
	for room in ordered:
		if room["id"] == selected_id: continue
		_number(room, Color(INK, .72), false)
	_draw_isle_arrows()
	_compass(CHART.end - Vector2(22, 24))
	var hero := _origin + _hero() * _scale
	if CHART.grow(4).has_point(hero):
		draw_circle(hero, 7, Color(SEAL, .18))
		var marker := PackedVector2Array([hero + Vector2(0, -6), hero + Vector2(5, 0), hero + Vector2(0, 6), hero + Vector2(-5, 0)])
		draw_colored_polygon(marker, Color("f2e2bc"))
		marker.append(marker[0])
		draw_polyline(marker, SEAL, 1.5)
	for room in ordered:
		if room["id"] == selected_id:
			_number(room, Color("f2e2bc"), true)
			_banner(room)

func _number(room: Dictionary, color: Color, chosen: bool) -> void:
	var center: Vector2 = _centers[room["id"]]
	var number := str(Layout.ROOMS.find(room) + 1)
	if chosen: draw_circle(center, 7.5, SEAL)
	var size_px := roundi(10 * _factor)
	var width: float = book.hud.title_font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x / _factor
	draw_set_transform(Vector2.ZERO)
	draw_string(book.hud.title_font, (center + Vector2(-width * .5, 3.5)) * _factor, number, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)

## Nome do lugar escolhido escrito na carta, numa faixa de papel.
func _banner(room: Dictionary) -> void:
	var text: String = room.get("label", room["name"])
	var size_px := roundi(11 * _factor)
	var width: float = book.hud.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x / _factor
	var center: Vector2 = _centers[room["id"]]
	var box := Rect2(center.x - width * .5 - 7, center.y - 29, width + 14, 17)
	box.position.x = clampf(box.position.x, CHART.position.x, CHART.end.x - box.size.x)
	box.position.y = maxf(box.position.y, CHART.position.y)
	draw_rect(box, Color("ead9b2"))
	draw_rect(box, SEAL, false, 1)
	draw_line(Vector2(center.x, box.end.y), center + Vector2(0, -8), SEAL, 1)
	draw_set_transform(Vector2.ZERO)
	draw_string(book.hud.title_font, (box.position + Vector2(7, 12.5)) * _factor, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, INK)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)

## Ilhas fora da carta: uma seta na borda aponta para cada uma já registrada.
func _draw_isle_arrows() -> void:
	if _islands_in_chart: return
	var known := []
	for room in rooms + _hinted:
		if room["id"] in ISLES: known.append(room)
	for room in known:
		var rect: Rect2i = room["rect"]
		var target: Vector2 = _origin + Layout.iso(Vector2(rect.position) + Vector2(rect.size) * .5) * _scale
		var tip := Vector2(clampf(target.x, CHART.position.x + 30, CHART.end.x - 30), CHART.end.y - 6)
		var color := Color(INK, .7) if room in rooms else Color(FADED, .6)
		var points := PackedVector2Array([tip, tip + Vector2(-4, -6), tip + Vector2(4, -6)])
		draw_colored_polygon(points, color)
		var text: String = room.get("label", room["name"])
		var size_px := roundi(9 * _factor)
		var width: float = book.hud.title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x / _factor
		draw_set_transform(Vector2.ZERO)
		draw_string(book.hud.title_font, (tip + Vector2(-width * .5, -10)) * _factor, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)

## Rosa dos ventos hermética, só tinta.
func _compass(center: Vector2) -> void:
	var ink := Color(INK, .55)
	for index in range(4):
		var direction := Vector2.UP.rotated(index * PI * .5)
		var side := direction.rotated(PI * .5) * 3
		draw_colored_polygon(PackedVector2Array([center + direction * 13, center + side, center - side]), ink if index == 0 else Color(FADED, .45))
	draw_arc(center, 6, 0, TAU, 20, ink, 1)
	draw_set_transform(Vector2.ZERO)
	draw_string(book.hud.title_font, (center + Vector2(-3, -15)) * _factor, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(9 * _factor), ink)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)
