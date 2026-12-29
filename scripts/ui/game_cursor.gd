extends Node
## Ponteiro do mouse. Jogando, some e não escapa da janela: quem mostra a mira é a marca no chão (aim_mark.gd).
## Nos menus vira uma pena de junco. Em diálogos e cenas só aparece se o jogador mexer o mouse.
const Prefs = preload("res://scripts/core/aim_prefs.gd")
const PEN := "res://assets/ui/cursor_pena.png"
const SCENES := ["dialog", "cena"]
const SHOW_SECONDS := 1.6
const TIP := Vector2(1, 1)

static var _pen_scale := 0

var game: Node
var _seconds := 0.0
var _focused := true


static func build(owner_game: Node) -> void:
	if not Prefs.modern(): return
	var cursor = load("res://scripts/ui/game_cursor.gd").new()
	cursor.name = "GameCursor"
	cursor.process_mode = Node.PROCESS_MODE_ALWAYS
	cursor.game = owner_game
	owner_game.add_child(cursor)


## Troca a seta do sistema pela pena, em pixels inteiros do tamanho da janela.
static func use_pen(window_height: int) -> void:
	if not Prefs.modern() or DisplayServer.get_name() == "headless": return
	var factor := clampi(roundi(window_height / 360.0), 2, 6)
	if factor == _pen_scale: return
	_pen_scale = factor
	var image := (load(PEN) as Texture2D).get_image()
	image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
	var texture := ImageTexture.create_from_image(image)
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(texture, shape, TIP * factor)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 1.0: _seconds = SHOW_SECONDS


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: _focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: _focused = true


func _process(delta: float) -> void:
	_seconds = maxf(0.0, _seconds - delta)
	use_pen(DisplayServer.window_get_size().y)
	var wanted := wanted_mode()
	if Input.mouse_mode != wanted: Input.mouse_mode = wanted


func wanted_mode() -> Input.MouseMode:
	if not _focused: return Input.MOUSE_MODE_VISIBLE
	var overlay: String = game.hud.overlay if game.hud != null else ""
	# Portas e a travessia entre torres: nada na tela além da cena.
	if game.house_busy: return Input.MOUSE_MODE_HIDDEN
	if game.opening_active or overlay in SCENES:
		return Input.MOUSE_MODE_VISIBLE if _seconds > 0.0 else Input.MOUSE_MODE_HIDDEN
	return Input.MOUSE_MODE_CONFINED_HIDDEN if overlay == "" else Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
