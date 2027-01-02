extends RefCounted
## Linguagem visual do caderno de pausa (docs/CADERNO_PAUSA_V8.md, revisão de 13/12/2026).
## Tudo no papel é tinta: botões comuns são molduras de tinta sobre o papiro, a ação
## principal é um lacre ocre e as abas são fitas de linho presas na lombada. Nada de
## blocos escuros de interface moderna em cima do papel.

const INK := Color("30291e")
const FADED := Color("766248")
const PAPER := Color("d9c6a0")
const PAPER_DEEP := Color("c9b28a")
const RULE := Color("8b6c42")
const SEAL := Color("6f3322")
const SEAL_LIGHT := Color("f2e2bc")
const GOLD := Color("b6975f")

## Cor de cada fita, na ordem das abas. Tons de tecido tingido, não de interface.
const RIBBONS := {
	"pause": Color("3f6660"),      # verde-azulado da capa do Senu
	"journal": Color("8a6a3e"),    # ocre
	"map": Color("5f6a44"),        # oliva
	"notes": Color("4a4f6a"),      # anil das anotações do Senu
	"tree": Color("46496e"),       # índigo
	"inventory": Color("7d4a2c"),  # ferrugem
	"skins": Color("59405f"),      # púrpura das vestes
	"settings": Color("5b5248"),   # terra
	"exit": Color("6e2e26"),       # lacre
}


static func box(fill: Color, border: Color, width := 1, bottom := 1, radius := 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.border_width_bottom = bottom
	style.set_corner_radius_all(radius)
	style.content_margin_left = 6
	style.content_margin_right = 6
	return style


## kind: "ink" (padrão, moldura de tinta), "seal" (ação principal), "quiet" (opção escolhida/realce leve).
static func skin_button(button: Button, kind := "ink") -> void:
	var states := {}
	match kind:
		"seal":
			states = {
				"normal": box(SEAL, Color("3f1b10"), 1, 2),
				"hover": box(Color("86412b"), Color("c49a5c"), 1, 2),
				"focus": box(Color("86412b"), Color("c49a5c"), 1, 2),
				"pressed": box(Color("5a281a"), Color("3f1b10"), 1, 1),
				"disabled": box(Color(.44, .25, .17, .30), Color(.30, .15, .09, .35), 1, 1),
			}
			button.add_theme_color_override("font_color", SEAL_LIGHT)
			button.add_theme_color_override("font_hover_color", Color("fff3d4"))
			button.add_theme_color_override("font_focus_color", Color("fff3d4"))
			button.add_theme_color_override("font_pressed_color", Color("fff3d4"))
			button.add_theme_color_override("font_disabled_color", Color("9a7f60"))
		"quiet":
			states = {
				"normal": box(Color(.43, .29, .12, .26), Color("5e4423"), 1, 2),
				"hover": box(Color(.43, .29, .12, .34), Color("5e4423"), 1, 2),
				"focus": box(Color(.43, .29, .12, .34), Color("5e4423"), 1, 2),
				"pressed": box(Color(.43, .29, .12, .40), Color("5e4423"), 1, 1),
				"disabled": box(Color(.43, .29, .12, .26), Color("5e4423"), 1, 2),
			}
			button.add_theme_color_override("font_color", Color("1d150c"))
			button.add_theme_color_override("font_hover_color", Color("1d150c"))
			button.add_theme_color_override("font_focus_color", Color("1d150c"))
			button.add_theme_color_override("font_pressed_color", Color("1d150c"))
			button.add_theme_color_override("font_disabled_color", Color("1d150c"))
		_:
			states = {
				"normal": box(Color(.36, .25, .12, .09), RULE, 1, 2),
				"hover": box(Color(.48, .32, .13, .22), Color("5e4423"), 1, 2),
				"focus": box(Color(.48, .32, .13, .22), Color("5e4423"), 1, 2),
				"pressed": box(Color(.36, .24, .10, .32), Color("5e4423"), 1, 1),
				"disabled": box(Color(.36, .25, .12, .04), Color(.55, .44, .28, .40), 1, 1),
			}
			button.add_theme_color_override("font_color", INK)
			button.add_theme_color_override("font_hover_color", Color("1d150c"))
			button.add_theme_color_override("font_focus_color", Color("1d150c"))
			button.add_theme_color_override("font_pressed_color", Color("1d150c"))
			button.add_theme_color_override("font_disabled_color", Color("9b8a6c"))
	for state in states:
		button.add_theme_stylebox_override(state, states[state])


## Divisor de página: fio de tinta com um losango no meio.
static func draw_divider(canvas: CanvasItem, from: Vector2, to: Vector2, alpha := .45) -> void:
	var middle := (from + to) * .5
	var color := Color(FADED, alpha)
	canvas.draw_line(from, middle - Vector2(7, 0), color, 1)
	canvas.draw_line(middle + Vector2(7, 0), to, color, 1)
	diamond(canvas, middle, 3, Color(RULE, alpha + .2))


static func diamond(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0)]), color)


## Fita de marcador com ponta em rabo de andorinha; `tip_x` é a ponta esquerda.
static func draw_ribbon(canvas: CanvasItem, tip_x: float, right_x: float, top: float, height: float, color: Color, active: bool) -> void:
	var notch := 7.0
	var body := PackedVector2Array([
		Vector2(tip_x, top), Vector2(right_x, top), Vector2(right_x, top + height),
		Vector2(tip_x, top + height), Vector2(tip_x + notch, top + height * .5)])
	var fill := color if active else color.darkened(.38)
	canvas.draw_colored_polygon(body, fill)
	# Trama do linho: duas linhas finas mais claras ao longo da fita.
	var weave := Color(1, .93, .78, .10 if active else .05)
	canvas.draw_line(Vector2(tip_x + notch + 2, top + 3), Vector2(right_x, top + 3), weave, 1)
	canvas.draw_line(Vector2(tip_x + notch + 2, top + height - 3), Vector2(right_x, top + height - 3), weave, 1)
	var edge := Color("d8b878") if active else Color(0, 0, 0, .45)
	var outline := body.duplicate()
	outline.append(body[0])
	canvas.draw_polyline(outline, edge, 1)
