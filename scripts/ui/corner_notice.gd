extends Control
## Avisos do jogo no canto inferior direito (25/12/2026, escolha de Kauã): só ícone e texto, sem
## caixa, em Alegreya Sans. Mostra o que hud.toast() recebe.
##
## O texto continua uma frase só, com " · " entre as partes: a primeira parte vira o título e o
## resto, a linha menor embaixo. "+1 Fragmento de Nous" vira "Fragmento de Nous +1".

const SANS = preload("res://assets/fonts/letra_leitura.tres")
const SANS_BOLD = preload("res://assets/fonts/letra_titulo.tres")
const SHADE := Color("050d10")
const LIGHT := Color("f2e9d3")
const SOFT := Color("d6d2bf")
const AMOUNT := Color("f0cf8c")
## Medidas em pixels de 1920 × 1080, as mesmas do aviso "Mapa atualizado".
const RIGHT := 1856.0
const BOTTOM := 1008.0
const MAX_WIDTH := 840.0
const TITLE := 38
const DETAIL := 30
const LEADING := 1.2
const ICON := 64.0
const GAP := 16.0
const MAP_NOTICE_ROOM := 76.0
const APPEAR := .25
const FADE := .5
const ICONS := [["Nous", "itens/fragmento"], ["Bálsamo", "itens/balsamo"], ["óbolo", "hud/obolo"]]
const ICON_FOLDER := "res://assets/ui/icones_v1/"
const Skins = preload("res://scripts/progression/senu_skins.gd")

var hud: Control
var _age := 0.0
var _source := ""
var _parts := {}
var _drawn := false
var _icons := {}

func setup(owner_hud: Control) -> void:
	hud = owner_hud
	name = "CornerNotice"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for pair in ICONS:
		var path: String = ICON_FOLDER + pair[1] + ".png"
		if ResourceLoader.exists(path): _icons[pair[1]] = load(path) as Texture2D
	for skin in Skins.SKINS: _icons["vestes/" + skin["id"]] = Skins.face(skin["id"])

func announce(text: String) -> void:
	_source = text
	_parts = parse(text)
	_age = 0.0
	queue_redraw()

## Separa título, quantia, linha de detalhe e ícone.
static func parse(text: String) -> Dictionary:
	var lines := text.split("\n", false)
	var segments := (lines[0] if lines.size() > 0 else "").split(" · ", false)
	var title := segments[0] if segments.size() > 0 else ""
	var amount := ""
	var space := title.find(" ")
	if title.begins_with("+") and space > 1 and title.substr(1, space - 1).is_valid_int():
		amount = title.left(space)
		title = title.substr(space + 1)
	var details := PackedStringArray()
	if segments.size() > 1: details.append(" · ".join(segments.slice(1)))
	for index in range(1, lines.size()): details.append(lines[index])
	# O ícone é só para o que Senu ganha; perigo, dica e erro ficam em texto.
	var icon := ""
	if title.begins_with("+ Nova veste: "):
		for skin in Skins.SKINS:
			if skin["name"] in title: icon = "vestes/" + skin["id"]
		title = title.trim_prefix("+ ")
	elif "+" in text:
		for pair in ICONS:
			if pair[0] in text:
				icon = pair[1]
				break
	return {"title": title, "amount": amount, "details": details, "icon": icon}

func _process(delta: float) -> void:
	if hud == null: return
	position = hud._offset
	size = Vector2(960, 540) * hud._factor
	# Mensagem posta antes de este nó existir.
	if _source != hud.message: announce(hud.message)
	_age += delta
	if _showing() or _drawn: queue_redraw()

func _showing() -> bool:
	return hud != null and hud.overlay == "" and hud.message_time > 0 and not _parts.is_empty()

## Pixels da janela por pixel do desenho de 1080p.
func _scale_px() -> float:
	return maxf(.01, .5 * hud._factor * get_viewport().get_final_transform().get_scale().x)

static func wrap_lines(text: String, face: Font, px: int, width: float) -> PackedStringArray:
	var result := PackedStringArray()
	var line := ""
	for word in text.split(" ", false):
		var proposed := word if line.is_empty() else line + " " + word
		if not line.is_empty() and face.get_string_size(proposed, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			result.append(line)
			line = word
		else: line = proposed
	if not line.is_empty(): result.append(line)
	return result

## Linhas prontas para desenhar, em pixels da janela, e a caixa que ocupam. Serve ao teste também.
func layout() -> Dictionary:
	var f := _scale_px()
	var rows: Array[Dictionary] = []
	var amount: String = _parts["amount"]
	var title_px := maxi(1, roundi(TITLE * f))
	var detail_px := maxi(1, roundi(DETAIL * f))
	var amount_w := 0.0
	if amount != "": amount_w = SANS_BOLD.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x + 14 * f
	for line in wrap_lines(_parts["title"], SANS_BOLD, title_px, MAX_WIDTH * f - amount_w):
		rows.append({"text": line, "face": SANS_BOLD, "px": title_px, "tail": "", "tail_w": 0.0})
	if amount != "" and not rows.is_empty():
		rows[-1]["tail"] = amount
		rows[-1]["tail_w"] = amount_w
	for detail in _parts["details"]:
		for line in wrap_lines(detail, SANS, detail_px, MAX_WIDTH * f):
			rows.append({"text": line, "face": SANS, "px": detail_px, "tail": "", "tail_w": 0.0})
	var widest := 0.0
	var height := 0.0
	for row in rows:
		row["w"] = row["face"].get_string_size(row["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, row["px"]).x + row["tail_w"]
		row["h"] = roundf(row["px"] * LEADING)
		widest = maxf(widest, row["w"])
		height += row["h"]
	var bottom := BOTTOM * f
	var map_notice: Variant = hud.get("_map_notice")
	if map_notice != null and not map_notice.notices.is_empty(): bottom -= MAP_NOTICE_ROOM * f
	var icon_w := (ICON + GAP) * f if _parts["icon"] != "" else 0.0
	return {"f": f, "rows": rows, "rect": Rect2(RIGHT * f - widest - icon_w, bottom - height, widest + icon_w, height)}

func _draw() -> void:
	_drawn = false
	if not _showing(): return
	_drawn = true
	var plan := layout()
	var f: float = plan["f"]
	var rect: Rect2 = plan["rect"]
	var appear := 1.0 - pow(1.0 - clampf(_age / APPEAR, 0, 1), 3)
	var alpha := appear * clampf(hud.message_time / FADE, 0, 1)
	var to_window := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var origin := (to_window.origin + Vector2(0, (1.0 - appear) * 16 * f)).round()
	# Desenha direto em pixels da janela, para as letras saírem no tamanho exato.
	draw_set_transform_matrix(to_window.affine_inverse())
	var texture: Texture2D = _icons.get(_parts["icon"])
	if texture != null:
		var whole := maxf(1, roundf(ICON * f / maxf(texture.get_width(), texture.get_height())))
		var box := texture.get_size() * whole
		var at := (origin + Vector2(rect.position.x + (ICON * f - box.x) * .5, rect.get_center().y - box.y * .5)).round()
		draw_texture_rect(texture, Rect2(at + Vector2(2, 2) * f, box), false, Color(0, 0, 0, .5 * alpha))
		draw_texture_rect(texture, Rect2(at, box), false, Color(1, 1, 1, alpha))
	# A cor dourada é a comum do HUD; as outras dizem algo (erro, vida, sombra) e ficam no título.
	var tint: Color = LIGHT if hud.message_color == hud.GOLD else hud.message_color.lerp(LIGHT, .25)
	var y := rect.position.y
	for row in plan["rows"]:
		var face: Font = row["face"]
		var at := (origin + Vector2(RIGHT * f - row["w"], y + (row["h"] - face.get_height(row["px"])) * .5 + face.get_ascent(row["px"]))).round()
		ink(self, face, at, row["text"], row["px"], tint if face == SANS_BOLD else SOFT, alpha, f)
		if row["tail"] != "":
			ink(self, face, at + Vector2(roundf(row["w"] - row["tail_w"] + 14 * f), 0), row["tail"], row["px"], AMOUNT, alpha, f)
		y += row["h"]
	draw_set_transform(Vector2.ZERO)

## Contorno escuro e macio em vez de caixa: lê sobre chão claro ou escuro.
static func ink(canvas: CanvasItem, face: Font, at: Vector2, text: String, px: int, color: Color, alpha: float, f: float) -> void:
	for ring in [[14, .16], [9, .28], [5, .6]]:
		canvas.draw_string_outline(face, at + Vector2(0, f), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(1, roundi(ring[0] * f)), Color(SHADE, ring[1] * alpha))
	canvas.draw_string(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(color, alpha))
