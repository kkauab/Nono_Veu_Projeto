extends ScrollContainer
## Coluna do caderno que rola (22/12/2026, letra maior): o que não cabe na página desce com a roda
## do mouse ou PageUp/PageDown, em vez de sair do papel. `painter` recebe a tela onde desenhar (em D,
## com a origem no canto da coluna) e devolve onde o conteúdo termina. Ver notebook_ink.gd.
const Ink = preload("res://scripts/ui/notebook_ink.gd")
var painter: Callable
var canvas: Control
## Fim do conteúdo desenhado, em D a partir do topo da coluna.
var bottom := 0.0
var _factor := 1.0

func setup(node_name: String, design: Rect2, ui_scale: float, paint: Callable) -> void:
	name = node_name
	painter = paint
	_factor = ui_scale
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	canvas = Control.new()
	canvas.name = "Paper"
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.draw.connect(_paint)
	add_child(canvas)
	place(design)
	get_v_scroll_bar().value_changed.connect(func(_v): refresh())
	get_v_scroll_bar().changed.connect(_refresh_parent)

func place(design: Rect2) -> void:
	position = design.position * .5 * _factor
	size = design.size * .5 * _factor
	set_meta("design_rect", design)

## Redesenha; `rewind` volta ao começo (outra entrada escolhida).
func refresh(rewind := false) -> void:
	if rewind: scroll_vertical = 0
	canvas.queue_redraw()
	_refresh_parent()

func _refresh_parent() -> void:
	var parent := get_parent() as CanvasItem
	if parent != null: parent.queue_redraw()

func _paint() -> void:
	if not painter.is_valid(): return
	Ink.begin(canvas, _factor)
	bottom = float(painter.call(canvas))
	var need := ceilf(bottom * .5 * _factor)
	if absf(canvas.custom_minimum_size.y - need) > .5: canvas.set_deferred("custom_minimum_size", Vector2(0, need))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.keycode not in [KEY_PAGEUP, KEY_PAGEDOWN]: return
	if get_v_scroll_bar().max_value <= size.y + 1: return
	scroll_vertical += int(size.y * .6) * (-1 if event.keycode == KEY_PAGEUP else 1)
	get_viewport().set_input_as_handled()
