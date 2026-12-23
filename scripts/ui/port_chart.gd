extends Control
## Mapa inteiro em tela cheia (22/12/2026, esboço à mão): o rolo de papiro com o porto desenhado
## por Senu (notebook_sketch_map.gd), só com as salas que ele conhece, e a costa seguindo para
## além das bordas. Roda aproxima, arrastar ou WASD move, Espaço volta a Senu, Esc dobra.
## Desenho no design de 1920 × 1080 (notebook_ink.gd).

const Layout = preload("res://scripts/world/port_layout.gd")
const Shop = preload("res://scripts/economy/shop_catalog.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const Sketch = preload("res://scripts/ui/notebook_sketch_map.gd")
const FRAME := preload("res://assets/ui/caderno_v2/rolo_moldura.png")
const FRAME_AT := Vector2(30, 15)
const FRAME_SCALE := 3.0
## O papel do rolo, em D: (32, 22) × 3 dentro da moldura.
const VIEW := Rect2(126, 81, 1666, 918)
## Escalas em D por unidade do mapa; a primeira mostra o porto inteiro.
const ZOOMS := [5.6, 7.0, 9.0, 12.0, 16.0]
const HOME := Vector2(8, 30)
const UNFOLD := .35
const CARTOUCHE_TOP := 748.0
const CARTOUCHE_HEIGHT := 164.0
const HINT_TOP := 928.0

var hud: Control
var game: Node2D
var rooms: Array[Dictionary] = []
var hinted: Array[Dictionary] = []
## Escala em D por unidade; centro da vista em (u, v).
var zoom := 5.6
var center := HOME
var sketch: RefCounted
var view: Control
var overlay: Control
var _close: Button
var _factor := 1.0
var _time := 0.0
var _dragging := false
var _drag_from := Vector2.ZERO
var _drag_center := Vector2.ZERO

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
	sketch = Sketch.new()
	sketch.known = rooms.map(func(r): return str(r["id"]))
	sketch.hinted = hinted.map(func(r): return str(r["id"]))
	sketch.current = str(game.current_room)
	sketch.size = VIEW.size
	# O cartucho, os atalhos e o botão ficam por cima do mapa: nomes não entram ali.
	sketch.blocked.assign([Rect2(170, CARTOUCHE_TOP, 500, CARTOUCHE_HEIGHT).grow(6), Rect2(170, HINT_TOP, 950, 36).grow(4), Rect2(1920 - 150 - 330, 904, 330, 64).grow(6)].map(func(r): return Rect2(r.position - VIEW.position, r.size)))
	_sync()
	view = Control.new()
	view.name = "ChartView"
	view.position = VIEW.position * .5 * _factor
	view.size = VIEW.size * .5 * _factor
	view.clip_contents = true
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.focus_mode = Control.FOCUS_ALL
	view.draw.connect(_draw_view)
	view.gui_input.connect(_view_input)
	add_child(view)
	overlay = Control.new()
	overlay.name = "ChartOverlay"
	overlay.size = size
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_close = Button.new()
	_close.name = "ChartClose"
	_close.tooltip_text = "Esc · Dobrar o mapa"
	for state in ["normal", "hover", "pressed", "focus", "disabled"]: _close.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.pressed.connect(hud._back)
	_close.mouse_entered.connect(queue_redraw)
	_close.mouse_exited.connect(queue_redraw)
	add_child(_close)
	_place_close()
	view.grab_focus.call_deferred()

func _place_close() -> void:
	var w := 12.0 + 76.0 + 14.0 + Ink.width(self, _factor, "Dobrar o mapa", Ink.BODY) + 22.0
	var rect := Rect2(1920 - 150 - w, 904, w, 60)
	_close.position = rect.position * .5 * _factor
	_close.size = rect.size * .5 * _factor
	_close.set_meta("design_rect", rect)

func _ready() -> void:
	if _close != null: _place_close()

func _process(delta: float) -> void:
	_time += delta
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): pan.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): pan.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): pan.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): pan.y += 1
	if pan != Vector2.ZERO:
		center += pan.normalized() * 600.0 * delta / zoom
		_sync()
	if _time < UNFOLD + .1 or pan != Vector2.ZERO:
		queue_redraw()
		view.queue_redraw()

## Senu em (u, v).
func hero_on_chart() -> Vector2:
	return Sketch.hero_on_map(game)

## Passa centro e escala ao esboço, mantendo a vista dentro do mundo desenhado.
func _sync() -> void:
	sketch.scale = zoom
	sketch.center = center
	sketch.clamp_center()
	center = sketch.center
	sketch.hero = hero_on_chart()

func center_on_senu() -> void:
	center = hero_on_chart()
	_sync()
	view.queue_redraw()

## Aproxima ou afasta um passo, mantendo fixo o ponto sob o cursor (em D da área do mapa).
func zoom_at(direction: float, design_point: Vector2) -> void:
	var index := ZOOMS.find(zoom)
	var next := clampi(index + (1 if direction > 1.0 else -1), 0, ZOOMS.size() - 1)
	if next == index: return
	var before := center + (design_point - VIEW.size * .5) / zoom
	zoom = ZOOMS[next]
	center = before - (design_point - VIEW.size * .5) / zoom
	_sync()
	view.queue_redraw()

func _view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var local: Vector2 = event.position / (.5 * _factor)
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_at(1.25, local)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_at(.8, local)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_drag_from = local
			_drag_center = center
		view.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		center = _drag_center - (event.position / (.5 * _factor) - _drag_from) / zoom
		_sync()
		view.queue_redraw()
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
				zoom_at(.8, VIEW.size * .5)
				view.accept_event()

func _unfold() -> float:
	var t := clampf(_time / UNFOLD, 0, 1)
	return 1.0 - pow(1.0 - t, 3)

## O fundo e o rolo (com a animação de desdobrar). O mapa fica em ChartView; cartucho, botão e
## atalhos em ChartOverlay.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _factor)
	draw_rect(Rect2(0, 0, 960, 540), Color(.02, .04, .05, .86))
	Ink.begin(self, _factor)
	var open := _unfold()
	if overlay != null: overlay.queue_redraw()
	view.modulate.a = clampf((open - .85) / .15, 0, 1)
	var frame_size := FRAME.get_size() * FRAME_SCALE
	var width := frame_size.x * lerpf(.08, 1.0, open)
	var shown := Rect2(FRAME_AT.x + (frame_size.x - width) * .5, FRAME_AT.y, width, frame_size.y)
	# Desenrola do centro para as pontas; as varetas acompanham as bordas.
	var source_w := FRAME.get_width() * lerpf(.08, 1.0, open)
	var source := Rect2((FRAME.get_width() - source_w) * .5, 0, source_w, FRAME.get_height())
	draw_texture_rect_region(FRAME, shown, source)
	if open < 1.0:
		var rod := Rect2(0, 0, 22, FRAME.get_height())
		draw_texture_rect_region(FRAME, Rect2(shown.position.x - 6, shown.position.y, 66, frame_size.y), rod)
		draw_texture_rect_region(FRAME, Rect2(shown.end.x - 60, shown.position.y, 66, frame_size.y), Rect2(FRAME.get_width() - 22, 0, 22, FRAME.get_height()))

## O cartucho com o nome do porto, os atalhos e o botão "Esc Dobrar o mapa", num filho acima de
## ChartView (o _draw do PortChart fica atrás dos filhos).
func _draw_overlay() -> void:
	if _unfold() < 1.0: return
	Ink.begin(overlay, _factor)
	var counts := "%d lugares · %d ouvidos" % [rooms.size(), hinted.size()]
	var box_w := Ink.width(overlay, _factor, "esboçado por Senu", Ink.BODY)
	box_w = maxf(maxf(box_w, Ink.width(overlay, _factor, counts, Ink.BODY)), Ink.width(overlay, _factor, "Porto dos Esquecidos", Ink.TITLE, true)) + 48
	var cartouche := Rect2(170, CARTOUCHE_TOP, box_w, CARTOUCHE_HEIGHT)
	overlay.draw_rect(cartouche, Color("e4d4ae"))
	Ink.frame(overlay, cartouche, Color("3a2a1c"), Color(0, 0, 0, 0))
	Ink.frame(overlay, cartouche.grow(-4), Color("8b6c42"), Color(0, 0, 0, 0))
	Ink.text(overlay, _factor, "Porto dos Esquecidos", cartouche.position + Vector2(24, 14), Ink.TITLE, Ink.INK, true)
	Ink.text(overlay, _factor, "esboçado por Senu", cartouche.position + Vector2(24, 72), Ink.BODY, Ink.NOTE)
	Ink.text(overlay, _factor, counts, cartouche.position + Vector2(24, 112), Ink.BODY, Ink.NOTE)
	var hint := "Roda: aproximar · Arrastar ou WASD: mover · Espaço: voltar a Senu"
	var at := Vector2(cartouche.position.x + 12, HINT_TOP)
	# Faixa de papel: com o mapa aproximado, a costa e as salas passam por baixo da dica.
	overlay.draw_rect(Rect2(at.x - 12, at.y - 4, Ink.width(overlay, _factor, hint, Ink.BODY) + 24, 42), Color(Sketch.HALO, .88))
	for offset in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
		Ink.text(overlay, _factor, hint, at + offset, Ink.BODY, Sketch.HALO)
	Ink.text(overlay, _factor, hint, at, Ink.BODY, Ink.NOTE)
	# Botão "Esc Dobrar o mapa".
	var rect: Rect2 = _close.get_meta("design_rect")
	var hot := _close.is_hovered() or _close.has_focus()
	overlay.draw_rect(Rect2(rect.position + Vector2(0, 4), rect.size), Color("3f1b10"))
	Ink.frame(overlay, rect, Color("c49a5c") if hot else Color("3f1b10"), Color("86412b") if hot else Ink.SEAL)
	var key := Rect2(rect.position + Vector2(10, 9), Vector2(76, 42))
	Ink.frame(overlay, key, Color("c49a5c"), Color(0, 0, 0, 0))
	Ink.text(overlay, _factor, "Esc", Vector2(key.position.x, key.position.y + 5), Ink.BODY, Ink.SEAL_LIGHT, false, 1, key.size.x)
	Ink.text(overlay, _factor, "Dobrar o mapa", Vector2(key.end.x + 14, rect.position.y + 14), Ink.BODY, Ink.SEAL_LIGHT)

func _draw_view() -> void:
	Ink.begin(view, _factor)
	# Véu de papel sobre as fibras do papiro, para a tinta ler bem.
	view.draw_rect(Rect2(Vector2.ZERO, VIEW.size), Color(Sketch.PAPER, .65))
	sketch.draw(view, _factor)
