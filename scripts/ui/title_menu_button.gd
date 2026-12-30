extends Button
## Opção da tela inicial: só a letra, sem caixa. A escolhida fica dourada, com um traço ao lado.
## Foco, área de clique e ação continuam os do botão nativo.
signal selection_sounded

const Feedback := preload("res://scripts/ui/ui_button_feedback.gd")
const Typography := preload("res://scripts/ui/ui_typography.gd")
const IDLE := Color("efe4cb")
const LIT := Color("ffd684")
const DASH := Color("f0c46c")
const NOTE := Color("d8c6a0")
## Passar pelas opções toca o começo do tema do jogo, uma nota por linha.
const MOVE := [
	preload("res://assets/audio/ui/titulo_passar_1.wav"), preload("res://assets/audio/ui/titulo_passar_2.wav"),
	preload("res://assets/audio/ui/titulo_passar_3.wav"), preload("res://assets/audio/ui/titulo_passar_4.wav")]
const CHOOSE := preload("res://assets/audio/ui/titulo_escolher.wav")
const BACK := preload("res://assets/audio/ui/titulo_voltar.wav")
const MOVE_DB := -6.0
const CHOOSE_DB := -9.0
## Medidas em 960×540.
const DASH_SIZE := Vector2(21, 2.25)
const DASH_GAP := 10.5

var ui_scale := 1.0
## Linha menor embaixo do nome, como o lugar em que a jornada parou.
var note := ""
## Posição na lista: escolhe a nota.
var line := 0
## Volta em vez de seguir: soa mais grave.
var goes_back := false
var _selected := false
var _hover := false
var _amount := 0.0
var _press := 0.0
var _held := false
var _silent_focus := false
var _sound_count := 0
var _click_count := 0
var _pointer_at_ready := Vector2.ZERO
var _first_pointer_entry := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta("title_menu_presentation", true)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pointer_at_ready = get_viewport().get_mouse_position()
	icon = null
	# O texto continua no botão para teclado e leitores; quem o desenha é _draw.
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	Feedback.install(self)
	mouse_entered.connect(_pointer_entered)
	mouse_exited.connect(_pointer_exited)
	focus_entered.connect(_keyboard_selected)
	focus_exited.connect(func():
		if not _hover: set_selected(false))
	button_down.connect(func():
		if disabled: return
		_held = true
		_click_count += 1
		Feedback.play_sound(self, BACK if goes_back else CHOOSE, CHOOSE_DB))
	button_up.connect(func(): _held = false)

func focus_silently() -> void:
	if disabled: return
	_silent_focus = true
	grab_focus()
	_silent_focus = false
	_activate(false)

## A escolha já foi feita: daqui até sumir, nem o ponteiro nem o teclado a acendem ou tocam.
## Parar o processamento não basta: o Godot ainda avisa quando o ponteiro entra no botão.
func retire() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_selected(value: bool) -> void:
	_selected = value and not disabled
	queue_redraw()

func _pointer_entered() -> void:
	if _hover: return
	_hover = true
	if disabled: return
	_silent_focus = true
	grab_focus()
	_silent_focus = false
	# Um menu que abre embaixo do ponteiro parado não é uma escolha nova.
	var audible := not _first_pointer_entry or get_viewport().get_mouse_position() != _pointer_at_ready
	_first_pointer_entry = false
	_activate(audible)

## A última opção tocada continua acesa: o teclado parte dela.
func _pointer_exited() -> void:
	_hover = false
	if not has_focus(): set_selected(false)

func _keyboard_selected() -> void:
	if not _silent_focus: _activate(true)

func _activate(audible: bool) -> void:
	if disabled: return
	for sibling in get_parent().get_children():
		if sibling.get_script() == get_script(): sibling.set_selected(sibling == self)
	if audible:
		Feedback.play_sound(self, MOVE[clampi(line, 0, MOVE.size() - 1)], MOVE_DB)
		_sound_count += 1
		selection_sounded.emit()

func _process(delta: float) -> void:
	if disabled:
		_selected = false
		_held = false
	_amount = lerpf(_amount, 1.0 if _selected else 0.0, 1.0 - exp(-delta * 13.0))
	_press = lerpf(_press, 1.0 if _held else 0.0, 1.0 - exp(-delta * 24.0))
	if not is_visible_in_tree():
		_hover = false
		_selected = false
	queue_redraw()

func animation_snapshot() -> Dictionary:
	return {"selected":_selected,"amount":_amount,"hover":_hover,"press":_press,
		"sound_count":_sound_count,"click_count":_click_count,"hit_rect":get_global_rect()}

func _draw() -> void:
	if not is_node_ready(): return
	var face := get_theme_font("font")
	var point := get_theme_font_size("font_size")
	var tall := 30.0 * ui_scale
	var top := (size.y - tall - (22.0 * ui_scale if note != "" else 0.0)) * .5
	var baseline := roundf(top + (tall - face.get_height(point)) * .5 + face.get_ascent(point))
	var shift := (DASH_SIZE.x + DASH_GAP) * ui_scale * _amount
	var tint := IDLE.lerp(LIT, _amount)
	tint = tint.darkened(.18 * _press)
	if disabled: tint = Color(IDLE, .4)
	if _amount > .01:
		var dash := Vector2(DASH_SIZE.x * _amount, DASH_SIZE.y) * ui_scale
		draw_rect(Rect2(Vector2(0, roundf(top + tall * .5)), dash), Color(DASH, _amount))
	draw_string(face, Vector2(shift, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, point, tint)
	if note != "":
		draw_string(Typography.body(), Vector2(shift, roundf(top + tall + 15 * ui_scale)), note, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(15 * ui_scale), NOTE)
