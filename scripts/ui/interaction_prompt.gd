extends Control
## Convite para interagir ("E · Examinar o selo"), ao lado do que está perto de Senu.
## Mesmo estilo dos avisos do canto (corner_notice.gd): Alegreya Sans com sombra macia, sem caixa.
## Só a tecla tem moldura, para se ler como tecla.

const CornerNotice = preload("res://scripts/ui/corner_notice.gd")
const FACE = CornerNotice.SANS_BOLD
## Medidas em pixels de 1920 × 1080.
const TEXT := 36
const KEY_TEXT := 30
const KEY := 46.0
const GAP := 16.0
const LEADING := 1.15
const MAX_WIDTH := 600.0
const OFFSET := Vector2(62, -54)
## Área livre dos outros elementos do HUD.
const SAFE := Rect2(64, 392, 1792, 432)
## A de uma peça que escolhe o lugar do convite (prompt_place): sobe até o título da área.
const SAFE_CHOSEN := Rect2(64, 212, 1792, 640)
const APPEAR := .16
const GOLD := Color("e8c98c")

var hud: Control
var key := "E"
var _target: Node2D
var _caption := ""
var _age := 0.0
var _drawn := false

func setup(owner_hud: Control) -> void:
	hud = owner_hud
	name = "InteractionPrompt"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func showing() -> bool:
	if hud == null or hud.game == null or hud.overlay != "": return false
	var game: Node = hud.game
	return game.nearest != null and is_instance_valid(game.nearest) and not game.respawning and not is_instance_valid(game.get("tower_item")) and str(game.nearest.label) != ""

func _process(delta: float) -> void:
	if hud == null: return
	position = hud._offset
	size = Vector2(960, 540) * hud._factor
	if showing():
		if hud.game.nearest != _target:
			_target = hud.game.nearest
			_age = 0.0
		_caption = _target.label
		_age += delta
		queue_redraw()
	else:
		_target = null
		if _drawn: queue_redraw()

## Tecla e linhas em pixels da janela, a partir do canto do HUD. Serve ao teste também.
func layout() -> Dictionary:
	var f := maxf(.01, .5 * hud._factor * get_viewport().get_final_transform().get_scale().x)
	var px := maxi(1, roundi(TEXT * f))
	var lines := CornerNotice.wrap_lines(_caption, FACE, px, MAX_WIDTH * f)
	var widest := 0.0
	for line in lines: widest = maxf(widest, FACE.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var row := roundf(px * LEADING)
	var box := Vector2((KEY + GAP) * f + widest, maxf(KEY * f, row * lines.size()))
	var screen: Vector2 = hud.game.call("world_to_ui", _target.global_position) if hud.game.has_method("world_to_ui") else _target.get_global_transform_with_canvas().origin
	var foot: Vector2 = (screen - hud._offset) / maxf(.01, hud._factor) * 2.0 * f
	var at := foot + OFFSET * f
	var chosen: Variant = _chosen(foot, Rect2(at, box), f)
	if chosen != null:
		return {"f": f, "px": px, "row": row, "lines": lines, "rect": Rect2(chosen.round(), box)}
	var limit := Rect2(SAFE.position * f, SAFE.size * f)
	at.x = clampf(at.x, limit.position.x, maxf(limit.position.x, limit.end.x - box.x))
	at.y = clampf(at.y, limit.position.y, maxf(limit.position.y, limit.end.y - box.y))
	return {"f": f, "px": px, "row": row, "lines": lines, "rect": Rect2(at.round(), box)}

## O lugar que a própria peça escolhe, para não tapar o que se precisa ver, ou null. Ela faz as
## contas em pixels do mundo; aqui se passa da janela para o mundo e de volta.
func _chosen(foot: Vector2, usual: Rect2, f: float) -> Variant:
	if not _target.has_method("prompt_place") or not hud.game.has_method("world_to_ui"): return null
	var step: Vector2 = hud.game.world_to_ui(_target.global_position + Vector2(64, 0)) - hud.game.world_to_ui(_target.global_position)
	var zoom := step.x / 64.0 / maxf(.01, hud._factor) * 2.0 * f
	if zoom <= 0.0: return null
	var from := func(area: Rect2) -> Rect2: return Rect2(_target.global_position + (area.position - foot) / zoom, area.size / zoom)
	var place: Variant = _target.prompt_place(from.call(usual), from.call(Rect2(SAFE_CHOSEN.position * f, SAFE_CHOSEN.size * f)))
	return null if place == null else foot + (place - _target.global_position) * zoom

func _draw() -> void:
	_drawn = false
	if not showing() or not is_instance_valid(_target): return
	_drawn = true
	var plan := layout()
	var f: float = plan["f"]
	var rect: Rect2 = plan["rect"]
	var alpha := 1.0 - pow(1.0 - clampf(_age / APPEAR, 0, 1), 3)
	var to_window := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	# Desenha direto em pixels da janela, para as letras saírem no tamanho exato.
	draw_set_transform_matrix(to_window.affine_inverse())
	var origin := to_window.origin.round() + rect.position
	_draw_key(Rect2(origin, Vector2.ONE * roundf(KEY * f)), f, alpha)
	var row: float = plan["row"]
	var px: int = plan["px"]
	var y := maxf(0, (KEY * f - row) * .5) if plan["lines"].size() == 1 else 0.0
	for line in plan["lines"]:
		var base := (origin + Vector2((KEY + GAP) * f, y + (row - FACE.get_height(px)) * .5 + FACE.get_ascent(px))).round()
		CornerNotice.ink(self, FACE, base, line, px, CornerNotice.LIGHT, alpha, f)
		y += row
	draw_set_transform(Vector2.ZERO)

func _draw_key(box: Rect2, f: float, alpha: float) -> void:
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color(CornerNotice.SHADE, .72 * alpha)
	cap.border_color = Color(GOLD, .9 * alpha)
	cap.set_border_width_all(maxi(1, roundi(2 * f)))
	cap.set_corner_radius_all(roundi(9 * f))
	cap.shadow_color = Color(CornerNotice.SHADE, .35 * alpha)
	cap.shadow_size = roundi(5 * f)
	draw_style_box(cap, box)
	var px := maxi(1, roundi(KEY_TEXT * f))
	var wide := FACE.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := box.position + Vector2((box.size.x - wide) * .5, (box.size.y - FACE.get_height(px)) * .5 + FACE.get_ascent(px))
	draw_string(FACE, at.round(), key, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(GOLD, alpha))
