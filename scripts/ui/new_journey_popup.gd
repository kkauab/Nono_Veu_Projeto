extends Control
## Confirmação da nova jornada, no lugar do menu e sem caixa. História e gravação ficam com o jogo.
signal confirmed
signal cancelled
const Typography = preload("res://scripts/ui/ui_typography.gd")
const Choice = preload("res://scripts/ui/title_menu_button.gd")
## Medidas em 960×540.
const AT := Vector2(66, 294)
const WIDE := 285.0
var _choice_pending := false
var _body: Label
var _cancel: Button

func configure(ui_scale: float, offset := Vector2.ZERO, place := "") -> void:
	name = "NewJourneyPopup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var content := VBoxContainer.new()
	content.name = "PopupPanel"
	content.position = offset + AT * ui_scale
	content.custom_minimum_size.x = WIDE * ui_scale
	content.add_theme_constant_override("separation", roundi(7 * ui_scale))
	add_child(content)
	var heading := Label.new()
	heading.text = "Começar de novo?"
	heading.add_theme_font_override("font", Typography.title())
	heading.add_theme_font_size_override("font_size", roundi(25.5 * ui_scale))
	heading.add_theme_color_override("font_color", Choice.LIT)
	content.add_child(heading)
	_body = Label.new()
	_body.name = "OverwriteWarning"
	_body.text = "A jornada guardada%s será substituída quando você meditar na primeira torre." % _at(place)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 240 * ui_scale
	_body.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_body.add_theme_font_override("font", Typography.body())
	_body.add_theme_font_size_override("font_size", roundi(16.5 * ui_scale))
	_body.add_theme_color_override("font_color", Choice.IDLE)
	content.add_child(_body)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", roundi(3 * ui_scale))
	content.add_child(actions)
	var confirm := _button(actions, "Começar de novo", "ConfirmNewJourney", ui_scale, 0)
	_cancel = _button(actions, "Voltar", "CancelNewJourney", ui_scale, 1)
	_cancel.goes_back = true
	confirm.pressed.connect(func(): _choose(true))
	_cancel.pressed.connect(func(): _choose(false))
	for button in [confirm, _cancel]:
		var other: Button = _cancel if button == confirm else confirm
		for property in ["focus_next", "focus_previous", "focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top", "focus_neighbor_bottom"]:
			button.set(property, button.get_path_to(other))
	_focus_cancel.call_deferred()

## "no Mercado das Cinzas", "na Cisterna dos Reflexos".
static func _at(place: String) -> String:
	if place == "": return ""
	var first := place.get_slice(" ", 0)
	return " %s %s" % ["na" if first.ends_with("a") or first == "Ponte" else "no", place]

func _button(parent: Node, caption: String, id: String, ui_scale: float, line: int) -> Button:
	var button := Choice.new()
	button.name = id
	button.text = caption
	button.ui_scale = ui_scale
	button.line = line
	button.custom_minimum_size = Vector2(WIDE, 34) * ui_scale
	button.add_theme_font_override("font", Typography.title())
	button.add_theme_font_size_override("font_size", roundi(22 * ui_scale))
	parent.add_child(button)
	return button

func _focus_cancel() -> void:
	if is_instance_valid(_cancel) and _cancel.is_inside_tree(): _cancel.focus_silently()

func _choose(new_journey: bool) -> void:
	if _choice_pending: return
	_choice_pending = true
	# Se arquivar falhar, a confirmação continua aberta para tentar de novo.
	_allow_retry.call_deferred()
	if new_journey: confirmed.emit()
	else: cancelled.emit()

func _allow_retry() -> void:
	_choice_pending = false

func show_error(message: String) -> void:
	_body.text = message
	_body.add_theme_color_override("font_color", Color("ffb3a1"))

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		Choice.Feedback.play_sound(self, Choice.BACK, Choice.CHOOSE_DB)
		_choose(false)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch: accept_event()
