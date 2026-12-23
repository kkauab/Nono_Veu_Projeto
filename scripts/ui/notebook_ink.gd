extends RefCounted
## Caderno v2 (16/12/2026): desenho em coordenadas do design de 1920 × 1080 ("D").
##
## O caderno ocupa 960 × 540 unidades lógicas, multiplicadas por hud._factor; o projeto ainda estica o
## canvas até a janela. Formas e texturas usam D (1 D = 1 pixel da janela em 1080p). O texto é
## desenhado direto em pixels da janela, posição arredondada, com a PixelOperator só em múltiplos de
## 16 px — a mesma regra da tela das Emanações — para não borrar em 1080p.
##
## Uso: no _draw do nó, chame begin(canvas, ui_scale) uma vez; depois todas as funções recebem D.

const Typography = preload("res://scripts/ui/ui_typography.gd")
const INK := Color("30291e")
const NOTE := Color("64513a")
const RULE := Color("b39a6e")
const FRAME := Color("8b6c42")
const LEAD := Color("a88b5e")
const TILE := Color(.47, .33, .16, .07)
const SEAL := Color("6f3322")
const SEAL_LIGHT := Color("f2e2bc")
const NATIVE_PX := 16
## Escala de letras do caderno (22/12/2026, pedido do Kauã: "as letras estão muito pequenas"), em
## pixels reais a 1080p: 16 só para o fólio, marcas mínimas e nomes dentro do desenho do mapa;
## 32 para tudo o que se lê; 48 nos títulos de entrada; 64 nos títulos de página.
const SMALL := 16
const BODY := 32
const TITLE := 48
const DISPLAY := 64
const LEADING := 40.0
## Só para os testes: quando é uma Array, cada texto desenhado entra nela com a sua caixa em D.
static var trace: Variant = null

## Fonte comum (PixelOperator Bold) e de títulos (PixelOperator HB), como no design.
static func font(heavy := false) -> Font:
	return Typography.body() if heavy else Typography.title()

static func window_scale(canvas: CanvasItem) -> float:
	if not canvas.is_inside_tree(): return 1.0
	return maxf(.01, canvas.get_viewport().get_final_transform().get_scale().x)

## D → pixels da janela (1 em 1080p).
static func factor(canvas: CanvasItem, ui_scale: float) -> float:
	return .5 * ui_scale * window_scale(canvas)

## Tamanho real da fonte: múltiplo de 16 px; abaixo de 1080p segue proporcional para caber. Numa
## janela quase em 1080p (com a barra de título, por exemplo) encosta no múltiplo de 16 vizinho,
## para as letras não ficarem com pixels desiguais.
static func px(canvas: CanvasItem, ui_scale: float, design: int) -> int:
	var f := factor(canvas, ui_scale)
	var raw := design * f
	var near := NATIVE_PX * maxi(1, roundi(raw / NATIVE_PX))
	if absf(near - raw) <= raw * .06: return near
	if f < .99: return maxi(1, roundi(raw))
	return NATIVE_PX * maxi(1, floori(raw / NATIVE_PX + .4))

## Transforma o desenho do nó para D.
static func begin(canvas: CanvasItem, ui_scale: float) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * .5 * ui_scale)

static func _to_window(canvas: CanvasItem) -> Transform2D:
	if not canvas.is_inside_tree(): return Transform2D.IDENTITY
	return canvas.get_viewport().get_final_transform() * canvas.get_global_transform_with_canvas()

## Largura do texto em D, medida no tamanho real.
static func width(canvas: CanvasItem, ui_scale: float, text: String, size := 16, heavy := false) -> float:
	return font(heavy).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px(canvas, ui_scale, size)).x / factor(canvas, ui_scale)

## Texto com o topo em `at` (D). align: 0 esquerda, 1 centro, 2 direita dentro de `box_width`.
static func text(canvas: CanvasItem, ui_scale: float, value: String, at: Vector2, size := 16, color := INK, heavy := false, align := 0, box_width := 0.0) -> float:
	var face := font(heavy)
	var real := px(canvas, ui_scale, size)
	var f := factor(canvas, ui_scale)
	var w := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, real).x / f
	var x := at.x
	if align == 1: x += (box_width - w) * .5
	elif align == 2: x += box_width - w
	var to_window := _to_window(canvas)
	var local := Vector2(x, at.y + (size - real / f) * .5) * .5 * ui_scale
	var origin := (to_window * local).round() + Vector2(0, roundf(face.get_ascent(real)))
	if trace is Array: trace.append({"canvas": canvas, "text": value, "rect": Rect2(x, at.y, w, size)})
	canvas.draw_set_transform_matrix(to_window.affine_inverse())
	canvas.draw_string(face, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, real, color)
	begin(canvas, ui_scale)
	return w

## Quebra por palavras para caber em `max_width` D.
static func wrap_lines(canvas: CanvasItem, ui_scale: float, value: String, max_width: float, size := 16, heavy := false) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in value.split(" ", false):
		var attempt := word if line == "" else line + " " + word
		if line != "" and width(canvas, ui_scale, attempt, size, heavy) > max_width:
			lines.append(line)
			line = word
		else:
			line = attempt
	if line != "": lines.append(line)
	return lines

## O primeiro texto da lista que cabe em `max_width`; se nenhum couber, o último, com reticências.
static func fitting(canvas: CanvasItem, ui_scale: float, options: Array, max_width: float, size := BODY, heavy := false) -> String:
	for option in options:
		if width(canvas, ui_scale, str(option), size, heavy) <= max_width: return str(option)
	var value := str(options[options.size() - 1])
	while value.length() > 2 and width(canvas, ui_scale, value.strip_edges() + "…", size, heavy) > max_width: value = value.left(value.length() - 1)
	return value.strip_edges() + "…"

## Parágrafo; devolve a altura usada em D.
static func paragraph(canvas: CanvasItem, ui_scale: float, value: String, at: Vector2, max_width: float, size := BODY, color := NOTE, line_height := LEADING, heavy := false) -> float:
	var lines := wrap_lines(canvas, ui_scale, value, max_width, size, heavy)
	for index in range(lines.size()):
		text(canvas, ui_scale, lines[index], at + Vector2(0, index * line_height), size, color, heavy)
	return lines.size() * line_height

## Título de página em 64 px, com o fio até a margem e a legenda embaixo. O conteúdo começa em 204 D.
static func page_title(canvas: CanvasItem, ui_scale: float, title: String, caption: String, at: Vector2, right: float) -> void:
	var w := text(canvas, ui_scale, title, at, DISPLAY, INK, true)
	canvas.draw_rect(Rect2(at.x + w + 14, at.y + 33, maxf(0, right - at.x - w - 14), 2), RULE)
	if caption != "": text(canvas, ui_scale, fitting(canvas, ui_scale, [caption], right - at.x), at + Vector2(0, 72), BODY, NOTE)

## Cabeçalho de seção: rótulo em caixa alta e fio até a margem.
static func heading(canvas: CanvasItem, ui_scale: float, label: String, at: Vector2, right: float, color := NOTE) -> void:
	var w := text(canvas, ui_scale, label.to_upper(), at, BODY, color)
	canvas.draw_rect(Rect2(at.x + w + 12, at.y + 16, maxf(0, right - at.x - w - 12), 2), RULE)

static func _dots(canvas: CanvasItem, from: float, to: float, y: float) -> void:
	var x := from
	while x < to:
		canvas.draw_rect(Rect2(x, y, 3, 3), LEAD)
		x += 9

## Linha de registro: rótulo, pontilhado e valor à direita. O valor que não cabe ao lado do rótulo
## desce para a linha seguinte. Devolve a altura usada.
static func ledger(canvas: CanvasItem, ui_scale: float, label: String, value: String, at: Vector2, right: float, color := INK, line_height := LEADING) -> float:
	return record(canvas, ui_scale, label, value, "", at, right, color, line_height)

## Linha de registro com nota: ao lado do rótulo quando cabe, embaixo dele quando não cabe.
static func record(canvas: CanvasItem, ui_scale: float, label: String, value: String, note: String, at: Vector2, right: float, color := INK, line_height := LEADING) -> float:
	var room := right - at.x
	var lw := text(canvas, ui_scale, label, at, BODY, color)
	var vw := width(canvas, ui_scale, value, BODY)
	var y := at.y
	if lw + vw + 24 > room:
		y += line_height
		y += paragraph(canvas, ui_scale, value, Vector2(at.x + 20, y), room - 20, BODY, color, line_height) - line_height
	else:
		text(canvas, ui_scale, value, Vector2(right - vw, y), BODY, color)
		var used := lw
		if note != "" and lw + 14 + width(canvas, ui_scale, note, BODY) + 24 + vw <= room:
			used += 14 + text(canvas, ui_scale, note, Vector2(at.x + lw + 14, y), BODY, NOTE)
			note = ""
		_dots(canvas, at.x + used + 10, right - vw - 12, y + 23)
	y += line_height
	if note != "": y += paragraph(canvas, ui_scale, note, Vector2(at.x + 20, y), room - 20, BODY, NOTE, line_height)
	return y - at.y

## Marca de rolagem na margem: trilho fino e a parte da lista que está à vista. Nada se tudo couber.
static func scroll_mark(canvas: CanvasItem, view: Rect2, scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	if bar.max_value <= bar.page + 1: return
	var track := Rect2(view.end.x + 10, view.position.y, 4, view.size.y)
	canvas.draw_rect(track, Color(RULE, .45))
	var length := maxf(36.0, track.size.y * bar.page / bar.max_value)
	var at := (track.size.y - length) * bar.value / maxf(1.0, bar.max_value - bar.page)
	canvas.draw_rect(Rect2(track.position.x - 2, track.position.y + at, 8, length), FRAME)

static func frame(canvas: CanvasItem, rect: Rect2, border := RULE, fill := TILE, thickness := 2.0) -> void:
	if fill.a > 0: canvas.draw_rect(rect, fill)
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, thickness)), border)
	canvas.draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - thickness), Vector2(rect.size.x, thickness)), border)
	canvas.draw_rect(Rect2(rect.position, Vector2(thickness, rect.size.y)), border)
	canvas.draw_rect(Rect2(rect.position + Vector2(rect.size.x - thickness, 0), Vector2(thickness, rect.size.y)), border)

## Barra de progresso em tinta (moldura, fundo de papel escuro e preenchimento).
static func bar(canvas: CanvasItem, rect: Rect2, fraction: float, fill: Color) -> void:
	frame(canvas, rect, FRAME, Color("cdb98f"))
	var inner := rect.grow(-4)
	canvas.draw_rect(Rect2(inner.position, Vector2(inner.size.x * clampf(fraction, 0, 1), inner.size.y)), fill)

static func diamond(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)]), color)

## Textura de pixel em escala inteira da janela, centrada em `center` e cabendo em `fit` D.
static func icon(canvas: CanvasItem, ui_scale: float, texture: Texture2D, center: Vector2, fit: float, modulate := Color.WHITE) -> void:
	if texture == null: return
	var f := factor(canvas, ui_scale)
	var biggest := maxf(texture.get_width(), texture.get_height())
	var whole := maxf(1.0, floorf(fit * f / biggest + .001))
	var native := texture.get_size() * whole
	var to_window := _to_window(canvas)
	var middle := to_window * (center * .5 * ui_scale)
	canvas.draw_set_transform_matrix(to_window.affine_inverse())
	canvas.draw_texture_rect(texture, Rect2((middle - native * .5).round(), native), false, modulate)
	begin(canvas, ui_scale)

## Retângulo em D → retângulo lógico do caderno (960 × 540), para botões.
static func logical(rect: Rect2) -> Rect2:
	return Rect2(rect.position * .5, rect.size * .5)
