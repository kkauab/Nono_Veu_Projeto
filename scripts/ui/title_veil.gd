extends Control
## Fundo da tela inicial (escolha de Kauã, 25/12/2026): o pôr do sol é o véu. O céu do deserto
## é um pano bordado, a fenda mostra a noite, e Senu caminha até ela. Ao começar a jornada o
## pano se abre inteiro. Arte própria, feita por tools/titulo_veu/pintar.py.

signal opened

const LOOP := preload("res://assets/ui/titulo_veu/veu_laco.webp")
const OPENING := preload("res://assets/ui/titulo_veu/veu_abre.webp")
const LOGO := preload("res://assets/ui/titulo_veu/logo.png")
const Typography := preload("res://scripts/ui/ui_typography.gd")
const FRAME := Vector2(640, 360)
const LOOP_FRAMES := 16
const LOOP_COLUMNS := 4
const OPENING_FRAMES := 10
const OPENING_COLUMNS := 5
const FRAME_SECONDS := .15
const UI_FADE := .6
const HOLD := .5
const DARKEN := .5
const LEAVE := .7
const TAGLINE := "A memória é a última margem."
## Medidas em 960×540, a mesma régua da interface.
const LOGO_AT := Vector2(63, 36)
const LOGO_WIDTH := 285.0
const TAGLINE_AT := Vector2(66, 268)

var clock := 0.0
var opening := false
var ui_alpha := 1.0
var _to_black := false
var _night := false
var _leaving := -1.0
var _shown := ""
var _logo: TextureRect

func _ready() -> void:
	name = "TelaDoVeu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo = TextureRect.new()
	_logo.texture = LOGO
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	resized.connect(_place)
	_place()

func _place() -> void:
	var unit := size.x / 960.0
	_logo.position = LOGO_AT * unit
	_logo.size = Vector2(LOGO_WIDTH, LOGO_WIDTH * LOGO.get_height() / LOGO.get_width()) * unit

## Chamado a cada troca de tela da interface.
func follow(overlay: String) -> void:
	if overlay in ["intro", "new_journey"]:
		if not visible or _night: _restart()
		show()
	elif visible and _night and overlay == "" and not _to_black: _leaving = 0.0   # a noite se desfaz sobre o mundo
	else:
		hide()
		_restart()

func _restart() -> void:
	clock = 0.0
	ui_alpha = 1.0
	opening = false
	_night = false
	_leaving = -1.0
	modulate.a = 1.0

## Abre o pano e avisa em `opened`. `to_black` escurece no fim, para a cena de abertura.
func open(to_black: bool) -> void:
	clock = 0.0
	opening = true
	_to_black = to_black

func length() -> float:
	return OPENING_FRAMES * FRAME_SECONDS + HOLD + (DARKEN if _to_black else 0.0)

func skip() -> void:
	if opening: clock = maxf(clock, length() - (DARKEN if _to_black else 0.0))

func frame() -> int:
	var index := int(clock / FRAME_SECONDS)
	return mini(index, OPENING_FRAMES - 1) if opening or _night else index % LOOP_FRAMES

func _process(delta: float) -> void:
	if not visible: return
	clock += delta
	if opening:
		ui_alpha = 1.0 - smoothstep(0, UI_FADE, clock)
		if clock >= length():
			opening = false
			_night = true
			opened.emit()
	if _leaving >= 0:
		_leaving += minf(delta, .05) / LEAVE
		modulate.a = 1.0 - smoothstep(0, 1, _leaving)
		if _leaving >= 1:
			hide()
			_restart()
	_logo.modulate.a = ui_alpha
	# Só redesenha quando o desenho muda: a pintura anda a menos de 7 quadros por segundo.
	var state := "%d %s %.2f %.2f" % [frame(), opening or _night, ui_alpha, _darkness()]
	if state != _shown:
		_shown = state
		queue_redraw()

func _darkness() -> float:
	if not _to_black or not (opening or _night): return 0.0
	return smoothstep(length() - DARKEN, length(), clock)

func _draw() -> void:
	var open_now := opening or _night
	var columns := OPENING_COLUMNS if open_now else LOOP_COLUMNS
	var index := frame()
	draw_texture_rect_region(OPENING if open_now else LOOP, Rect2(Vector2.ZERO, size), Rect2(Vector2(index % columns, index / columns) * FRAME, FRAME))
	if ui_alpha > 0:
		var unit := size.x / 960.0
		draw_string(Typography.body(), TAGLINE_AT * unit, TAGLINE, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(16.5 * unit), Color(Color("e6d6b2"), ui_alpha))
	var dark := _darkness()
	if dark > 0: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dark))
