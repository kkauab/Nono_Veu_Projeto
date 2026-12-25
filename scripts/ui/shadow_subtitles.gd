extends "res://scripts/ui/portrait_dialogue.gd"
## Legenda do teatro de sombras: o mesmo motor de fala dos retratos (escrita, tempo da boca e
## vozes), sem busto e sem caixa. Nome em dourado e a fala embaixo, no escuro da base do pano.

const SANS = preload("res://assets/fonts/AlegreyaSans-Medium.ttf")
const SANS_BOLD = preload("res://assets/fonts/AlegreyaSans-Bold.ttf")
const SPOKEN := Rect2(190, 610, 900, 96)
const SPOKEN_SIZE := 27
const NAME_AT := 598.0
const NAMES := {"SENU": "Senu", "PESCADOR": "Pescador"}
const SHADE := Color(.02, .02, .03, .9)

## Djedi só ganha nome na legenda depois de dizer como se chama.
var known_name := ""

func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_font = SANS
	_name_font = SANS_BOLD
	_body.add_theme_font_override("normal_font", SANS)
	_body.add_theme_color_override("font_shadow_color", SHADE)
	_body.add_theme_constant_override("shadow_outline_size", 6)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_geometry()

func resources_ready() -> bool:
	return SANS != null and SANS_BOLD != null

func shown_name() -> String:
	if active_speaker == "PESCADOR" and known_name != "": return known_name
	return NAMES.get(active_speaker, active_speaker.capitalize())

func _geometry() -> void:
	super()
	if not is_instance_valid(_body): return
	var area := _physical(_spoken_area())
	_body.position = area.position.round()
	_body.size = area.size.round()
	_body.add_theme_font_size_override("normal_font_size", roundi(SPOKEN_SIZE * _factor))
	_body.add_theme_constant_override("line_separation", 0)

## Fala comprida vira duas linhas parecidas, em vez de deixar uma palavra sozinha embaixo.
func _spoken_area() -> Rect2:
	var whole := SANS.get_string_size(full_text, HORIZONTAL_ALIGNMENT_LEFT, -1, SPOKEN_SIZE).x
	if whole <= SPOKEN.size.x: return SPOKEN
	var rows := ceilf(whole / SPOKEN.size.x)
	var wide := minf(SPOKEN.size.x, whole / rows + 110.0)
	return Rect2(640 - wide * .5, SPOKEN.position.y, wide, SPOKEN.size.y)

func layout_snapshot() -> Dictionary:
	var result := super()
	result["box"] = _physical(SPOKEN)
	result["text"] = _physical(_spoken_area())
	result["text_font_size"] = roundi(SPOKEN_SIZE * _factor)
	return result

func _fit_text() -> void: pass

## Clicar em qualquer lugar avança: não há mais caixa para acertar.
func _gui_input(event: InputEvent) -> void:
	if not visible: return
	var pressed := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton: pressed = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if pressed:
		advance_requested.emit()
		accept_event()

func _draw() -> void:
	if not visible or _font == null or full_text.is_empty(): return
	var point := roundi(22 * _factor)
	var title := shown_name()
	var wide := SANS_BOLD.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	var at := _offset + Vector2(640, NAME_AT) * _factor
	draw_string_outline(SANS_BOLD, (at - Vector2(wide * .5, 0)).round(), title, HORIZONTAL_ALIGNMENT_LEFT, -1, point, roundi(5 * _factor), SHADE)
	draw_string(SANS_BOLD, (at - Vector2(wide * .5, 0)).round(), title, HORIZONTAL_ALIGNMENT_LEFT, -1, point, Color("e8c98c"))
	for side: float in [-1.0, 1.0]:
		var from := at + Vector2(side * (wide * .5 + 14 * _factor), -7 * _factor)
		draw_line(from, from + Vector2(side * 34 * _factor, 0), Color(.78, .64, .4, .5), 1)
	if is_revealed():
		var hint := "Enter / E: continuar"
		var small := roundi(17 * _factor)
		var hint_wide := SANS.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var place := _offset + Vector2(1240, 698) * _factor - Vector2(hint_wide, 0)
		var soft := .55 + .2 * sin(_clock * 3.0)
		draw_string(SANS, place.round(), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(.93, .88, .76, soft))
