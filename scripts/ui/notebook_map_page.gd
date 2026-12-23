extends Control
## Página "Mapa" do caderno (22/12/2026, esboço à mão). À esquerda, os lugares que Senu visitou
## (a sala dele marcada) e o escolhido em destaque; à direita, o esboço do porto desenhado por
## Senu (notebook_sketch_map.gd), centrado na sala escolhida, e o botão para abrir o mapa inteiro.
## Tudo desenhado no design de 1920 × 1080 (notebook_ink.gd); as linhas da lista são botões.
const Layout = preload("res://scripts/world/port_layout.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const Sketch = preload("res://scripts/ui/notebook_sketch_map.gd")
const LEFT_X := 316.0
const RIGHT_X := 1016.0
const COLUMN := 572.0
const LIST_TOP := 252.0
## Nove linhas inteiras de 46 D; o quadro do lugar escolhido fica embaixo, até 860.
const LIST_BOTTOM := 670.0
const ROW := 46.0
const BOX_TOP := 682.0
const UNFOLD_LABEL := "Abrir mapa inteiro"
## Onde o esboço fica na página direita, em D, e a escala dele (D por unidade do mapa).
const MAP_RECT := Rect2(1016, 146, 572, 600)
const MAP_SCALE := 6.4
const SEAL := Color("9a3a26")
var book: Control
var selected_id := ""
var rooms: Array[Dictionary] = []
var sketch: RefCounted
var _hinted: Array[Dictionary] = []
var _rows: Dictionary = {}
var _factor := 1.0
var _list: ScrollContainer
var _view: Control

func configure(owner_book: Control) -> void:
	book = owner_book
	_factor = book._ui_scale
	name = "NotebookMapPage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(960, 540) * _factor
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var data: Dictionary = book.game.store.data
	for room in Layout.ROOMS:
		if room["id"] in data["visited"] or room["id"] == book.game.current_room:
			rooms.append(room)
		elif Shop.reveals_map(data) and room["id"] not in Shop.MAP_HIDDEN:
			_hinted.append(room)
	sketch = Sketch.new()
	sketch.known = rooms.map(func(r): return str(r["id"]))
	sketch.hinted = _hinted.map(func(r): return str(r["id"]))
	sketch.current = str(book.game.current_room)
	sketch.scale = MAP_SCALE
	sketch.size = MAP_RECT.size
	sketch.hero = Sketch.hero_on_map(book.game)
	sketch.center = Sketch.room_center(sketch.current)
	sketch.clamp_center()
	_view = Control.new()
	_view.name = "NotebookSketch"
	_place(_view, MAP_RECT)
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.draw.connect(_draw_sketch)
	add_child(_view)
	var unfold := Button.new()
	unfold.name = "NotebookUnfoldChart"
	unfold.tooltip_text = "Abrir o mapa inteiro (M)"
	_blank(unfold)
	_place(unfold, _unfold_rect())
	unfold.pressed.connect(func(): book.hud.show_overlay("chart"))
	add_child(unfold)
	if rooms.is_empty():
		queue_redraw()
		return
	_list = ScrollContainer.new()
	_list.name = "NotebookRooms"
	_place(_list, Rect2(LEFT_X, LIST_TOP, COLUMN, LIST_BOTTOM - LIST_TOP))
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_list.follow_focus = true
	_list.get_v_scroll_bar().value_changed.connect(func(_v): queue_redraw())
	add_child(_list)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	_list.add_child(column)
	column.sort_children.connect(queue_redraw)
	for room in rooms:
		var id: String = room["id"]
		var row := Button.new()
		row.name = "Room_" + id
		row.custom_minimum_size = Vector2(0, ROW) * .5 * _factor
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.tooltip_text = str(room["name"])
		_blank(row)
		row.pressed.connect(func(): select_room(id))
		row.focus_entered.connect(func(): select_room(id))
		column.add_child(row)
		_rows[id] = row
	selected_id = str(book.hud.get("_book_map_selected"))
	if not _rows.has(selected_id): selected_id = str(book.game.current_room) if _rows.has(str(book.game.current_room)) else rooms[0]["id"]
	select_room(selected_id)

func _ready() -> void:
	# Agora com a medida real do texto, o botão encosta na margem direita.
	var unfold := get_node_or_null("NotebookUnfoldChart") as Button
	if unfold != null: _place(unfold, _unfold_rect())

func _unfold_rect() -> Rect2:
	var w := Ink.width(self, _factor, UNFOLD_LABEL, Ink.BODY) + 28.0
	return Rect2(RIGHT_X + COLUMN - w, 78, w, 48)

func _blank(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)

func _place(control: Control, design: Rect2) -> void:
	control.position = design.position * .5 * _factor
	control.size = design.size * .5 * _factor
	control.set_meta("design_rect", design)

## Escolhe a sala na lista: o esboço vai até ela e o nome dela ganha plaqueta.
func select_room(id: String) -> void:
	if not _rows.has(id): return
	selected_id = id
	book.hud.set("_book_map_selected", id)
	if sketch != null:
		sketch.selected = id
		sketch.center = Sketch.room_center(id)
		sketch.clamp_center()
	queue_redraw()
	if _view != null: _view.queue_redraw()

func _design_rect(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	var origin := get_global_rect().position
	return Rect2((rect.position - origin) / (.5 * _factor), rect.size / (.5 * _factor))

func _draw() -> void:
	if book == null: return
	Ink.begin(self, _factor)
	var right := LEFT_X + COLUMN
	Ink.page_title(self, _factor, "MAPA", "Desenhado à mão por Senu.", Vector2(LEFT_X, 80), right)
	Ink.heading(self, _factor, "Lugares visitados · %d" % rooms.size(), Vector2(LEFT_X, 208), right, Ink.INK)
	if rooms.is_empty():
		Ink.paragraph(self, _factor, "Explore o Porto para Senu desenhar seus lugares.", Vector2(LEFT_X, LIST_TOP), COLUMN, Ink.BODY, Ink.INK)
	else:
		_draw_list()
	_draw_right()

func _draw_list() -> void:
	var view := Rect2(LEFT_X, LIST_TOP, COLUMN, LIST_BOTTOM - LIST_TOP)
	var here := str(book.game.current_room)
	for room in rooms:
		var id: String = room["id"]
		var row: Button = _rows[id]
		var rect := _design_rect(row)
		if rect.position.y < view.position.y - 1 or rect.end.y > view.end.y + 1: continue
		var chosen := id == selected_id
		if chosen: Ink.frame(self, rect.grow_individual(0, -1, 0, -1), SEAL, Color(SEAL, .12))
		elif row.is_hovered() or row.has_focus(): Ink.frame(self, rect.grow_individual(0, -1, 0, -1), Ink.RULE, Color(.47, .33, .16, .08))
		else: draw_rect(Rect2(rect.position.x, rect.end.y - 2, rect.size.x, 2), Color(.55, .42, .26, .30))
		# O losango de lacre marca a sala de Senu; o quadro embaixo diz por extenso.
		var tag_w := 0.0
		if id == here:
			tag_w = 30.0
			Ink.diamond(self, Vector2(rect.end.x - 22, rect.get_center().y), 9, SEAL)
		var label := Ink.fitting(self, _factor, [room["name"], room.get("label", room["name"])], rect.size.x - 24 - tag_w)
		Ink.text(self, _factor, label, Vector2(rect.position.x + 12, rect.position.y + 7), Ink.BODY, Ink.INK)
	Ink.scroll_mark(self, view, _list)
	# Detalhe do lugar escolhido.
	var picked: Dictionary = {}
	for room in rooms:
		if room["id"] == selected_id: picked = room
	if picked.is_empty(): return
	var note := "Senu está aqui." if selected_id == here else "Um lugar que Senu já desenhou."
	var lines := Ink.wrap_lines(self, _factor, str(picked["name"]), COLUMN - 32, Ink.TITLE, true)
	var box := Rect2(LEFT_X, BOX_TOP, COLUMN, 66 + lines.size() * 50)
	Ink.frame(self, box, SEAL, Color(SEAL, .06))
	var y := box.position.y + 10
	for line in lines:
		Ink.text(self, _factor, line, Vector2(LEFT_X + 16, y), Ink.TITLE, Ink.INK, true)
		y += 50.0
	Ink.text(self, _factor, note, Vector2(LEFT_X + 16, y + 8), Ink.BODY, Ink.NOTE)

func _draw_right() -> void:
	var unfold := get_node_or_null("NotebookUnfoldChart") as Button
	var unfold_rect: Rect2 = unfold.get_meta("design_rect") if unfold != null else Rect2(RIGHT_X + COLUMN, 78, 0, 48)
	Ink.heading(self, _factor, "Esboço do porto", Vector2(RIGHT_X, 86), unfold_rect.position.x - 14)
	if unfold != null:
		var hot := unfold.is_hovered() or unfold.has_focus()
		draw_rect(Rect2(unfold_rect.position + Vector2(0, 2), unfold_rect.size), Ink.FRAME)
		Ink.frame(self, unfold_rect, Color("5e4423") if hot else Ink.FRAME, Color(.48, .32, .13, .22) if hot else Color("d6c39b"))
		Ink.text(self, _factor, UNFOLD_LABEL, Vector2(unfold_rect.position.x, unfold_rect.position.y + 8), Ink.BODY, Ink.INK, false, 1, unfold_rect.size.x)
	# Legenda do esboço, em duas linhas.
	var y := MAP_RECT.end.y + 18
	var x := RIGHT_X
	var loop := PackedVector2Array()
	for step in range(25): loop.append(Vector2(x + 20, y + 16) + Vector2(cos(step / 24.0 * TAU) * 19, sin(step / 24.0 * TAU) * 13))
	draw_polyline(loop, Sketch.RED, 3.0, true)
	Ink.diamond(self, Vector2(x + 20, y + 16), 7, Ink.SEAL)
	x += 52 + Ink.text(self, _factor, "onde Senu está", Vector2(x + 52, y), Ink.BODY, Ink.NOTE) + 44
	draw_line(Vector2(x, y + 17), Vector2(x + 40, y + 17), Sketch.INK, 3.0, true)
	Ink.text(self, _factor, "caminho", Vector2(x + 52, y), Ink.BODY, Ink.NOTE)
	Ink.text(self, _factor, "?", Vector2(RIGHT_X + 13, y + 42), Ink.BODY, Sketch.NOTE, true)
	Ink.text(self, _factor, "ouvido, não visitado", Vector2(RIGHT_X + 52, y + 42), Ink.BODY, Ink.NOTE)

func _draw_sketch() -> void:
	if sketch == null: return
	Ink.begin(_view, _factor)
	sketch.draw(_view, _factor)
