extends Control
## Página "Vestes" do caderno (01/01/2027, desenho aprovado por Kauã no canvas "Skins do Senu"): à esquerda,
## Senu com a veste escolhida e a arma que está na mão, para girar, correr e golpear; à direita, as seis
## vestes, como liberar cada uma e o botão de vestir. Regras em senu_skins.gd; só aparência.
## Desenho no design de 1920 × 1080 (notebook_ink.gd).
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const Skins = preload("res://scripts/progression/senu_skins.gd")
const View = preload("res://scripts/actors/senu_3d2d_view.gd")
const LEFT_X := 316.0
const RIGHT_X := 1016.0
const COLUMN := 572.0
const TOP := 84.0
const STAGE := Rect2(LEFT_X - 56, 212, COLUMN + 100, 470)
const FEET := Vector2(330, 408)
## Pixels do design por pixel do sprite; na janela vira sempre um número inteiro.
const ZOOM := 6.0
const CLIPS := [["repouso", "Parado"], ["corrida", "Correr"], ["golpe_2", "Golpear"]]
const PAUSE_AFTER_HIT := .55
const CARD := Vector2(180, 200)
const CARD_GAP := 16.0
const CARDS_Y := 136.0
const WEAR := Rect2(RIGHT_X, 796, COLUMN, 60)
const SHADOW := Color(.37, .26, .12, .34)

var book: Control
var selected := "base"
var direction := 1
var clip := "repouso"
var clock := 0.0
var _factor := 1.0
var _stage: Control
var _faces := {}


func configure(owner_book: Control) -> void:
	book = owner_book
	_factor = book._ui_scale
	name = "NotebookSkinsPage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(960, 540) * _factor
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	selected = Skins.worn(_data())
	_stage = Control.new()
	_stage.name = "SkinStage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_place(_stage, STAGE)
	_stage.draw.connect(_draw_stage)
	add_child(_stage)
	_button("SkinTurnLeft", Rect2(LEFT_X, 700, 64, 56), "Girar para a esquerda", func(): turn(1))
	_button("SkinTurnRight", Rect2(LEFT_X + COLUMN - 64, 700, 64, 56), "Girar para a direita", func(): turn(-1))
	for index in range(CLIPS.size()):
		var id: String = CLIPS[index][0]
		_button("SkinClip_" + id, _clip_rect(index), CLIPS[index][1], func(): play(id))
	for index in range(Skins.SKINS.size()):
		var id: String = Skins.SKINS[index]["id"]
		_faces[id] = {true: Skins.card(id, true), false: Skins.card(id, false)}
		var card := _button("Skin_" + id, _card_rect(index), str(Skins.SKINS[index]["name"]), func(): select_skin(id))
		card.focus_entered.connect(func(): select_skin(id))
	_button("SkinWear", WEAR, "", wear)
	_refresh()
	book._entry_focus = get_node("Skin_" + selected)


func _exit_tree() -> void:
	View.forget()


func _data() -> Dictionary:
	return book.game.store.data


func _place(control: Control, design: Rect2) -> void:
	control.position = design.position * .5 * _factor
	control.size = design.size * .5 * _factor
	control.set_meta("design_rect", design)


func _button(id: String, design: Rect2, tip: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.tooltip_text = tip
	_place(button, design)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	for change in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
		change.connect(queue_redraw)
	add_child(button)
	return button


func _clip_rect(index: int) -> Rect2:
	var width := (COLUMN - 24.0) / 3.0
	return Rect2(LEFT_X + index * (width + 12.0), 796, width, 60)


func _card_rect(index: int) -> Rect2:
	return Rect2(Vector2(RIGHT_X + (index % 3) * (CARD.x + CARD_GAP), CARDS_Y + (index / 3) * (CARD.y + CARD_GAP)), CARD)


func turn(step: int) -> void:
	direction = posmod(direction + step, 8)
	_refresh()


func play(id: String) -> void:
	clip = id
	clock = 0.0
	_refresh()


func select_skin(id: String) -> void:
	if id == selected: return
	selected = id
	_refresh()


func wear() -> void:
	if not Skins.wear(selected, _data()): return
	book.game.player.queue_redraw()
	_refresh()


func _refresh() -> void:
	var button := get_node_or_null("SkinWear") as Button
	if button != null:
		button.disabled = selected == Skins.worn(_data()) or not Skins.unlocked(selected, _data())
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	queue_redraw()
	_stage.queue_redraw()


func _process(delta: float) -> void:
	clock += delta
	_stage.queue_redraw()


func _group() -> String:
	var group := str(book.game.player.equipped_weapon().get("category"))
	return group if View.SETS.has(group) else "espada"


## A figura, em pixels inteiros da janela, com os pés sempre no mesmo lugar da página.
func _draw_stage() -> void:
	var sheet = View.sheet(View.find(_group(), clip), "" if selected == Skins.BASE else selected)
	if sheet == null: return
	var length: float = sheet.duration(clip)
	var time := clock if sheet.is_loop(clip) else minf(fposmod(clock, length + PAUSE_AFTER_HIT), length - .001)
	var cel: Array = sheet.cel(clip, direction, sheet.frame_index(clip, time))
	var region: Rect2 = cel[0]
	var whole := maxf(1.0, floorf(ZOOM * Ink.factor(_stage, _factor) + .001))
	var to_window := Ink._to_window(_stage)
	var feet := (to_window * (FEET * .5 * _factor)).round()
	_stage.draw_set_transform_matrix(to_window.affine_inverse())
	for row in [[-9, -1, 19, 3], [-7, -2, 15, 5]]:
		_stage.draw_rect(Rect2(feet + Vector2(row[0], row[1]) * whole, Vector2(row[2], row[3]) * whole), SHADOW)
	_stage.draw_texture_rect_region(sheet.atlas, Rect2(feet + (cel[1] as Vector2) * whole, region.size * whole), region)


func _hot(id: String) -> bool:
	var button := get_node_or_null(id) as Button
	return button != null and (button.is_hovered() or button.has_focus())


func _draw() -> void:
	var data := _data()
	var skin := Skins.definition(selected)
	var open := Skins.unlocked(selected, data)
	var worn := Skins.worn(data)
	Ink.begin(self, _factor)
	Ink.page_title(self, _factor, "VESTES", "Vestindo " + str(Skins.definition(worn)["name"]), Vector2(LEFT_X, 80), LEFT_X + COLUMN)
	for side in [["SkinTurnLeft", -1.0], ["SkinTurnRight", 1.0]]:
		var rect: Rect2 = get_node(side[0]).get_meta("design_rect")
		Ink.frame(self, rect, Ink.SEAL if _hot(side[0]) else Ink.FRAME)
		var middle := rect.get_center()
		var reach: float = 9.0 * side[1]
		draw_polyline(PackedVector2Array([middle + Vector2(-reach, -14), middle + Vector2(reach, 0), middle + Vector2(-reach, 14)]), Ink.INK, 5.0)
	for index in range(CLIPS.size()):
		var on: bool = clip == CLIPS[index][0]
		_tablet(_clip_rect(index), CLIPS[index][1], on, _hot("SkinClip_" + CLIPS[index][0]), Color("3f6660"))
	# As seis vestes.
	var count := "%d de %d" % [Skins.available(data).size(), Skins.SKINS.size()]
	var count_w := Ink.width(self, _factor, count, Ink.BODY)
	Ink.heading(self, _factor, "Escolha uma veste", Vector2(RIGHT_X, TOP), RIGHT_X + COLUMN - count_w - 14)
	Ink.text(self, _factor, count, Vector2(RIGHT_X + COLUMN - count_w, TOP), Ink.BODY, Ink.NOTE)
	for index in range(Skins.SKINS.size()):
		_draw_card(index, data, worn)
	var y := CARDS_Y + CARD.y * 2 + CARD_GAP + 14.0
	Ink.text(self, _factor, str(skin["name"]), Vector2(RIGHT_X, y), Ink.TITLE, Ink.INK, true)
	y += 58.0
	Ink.text(self, _factor, str(skin["place"]), Vector2(RIGHT_X, y), Ink.BODY, Ink.NOTE)
	y += 50.0
	y += Ink.paragraph(self, _factor, str(skin["text"]), Vector2(RIGHT_X, y), COLUMN, Ink.BODY, Ink.INK)
	set_meta("text_bottom", y)
	if selected == worn: _tablet(WEAR, "Em uso", false, false, Ink.SEAL)
	elif open: _tablet(WEAR, "Vestir", true, _hot("SkinWear"), Ink.SEAL)
	else: _tablet(WEAR, Ink.fitting(self, _factor, [Skins.how(selected, data), skin["how"]], COLUMN - 24), false, false, Ink.SEAL)


func _draw_card(index: int, data: Dictionary, worn: String) -> void:
	var id: String = Skins.SKINS[index]["id"]
	var rect := _card_rect(index)
	var on := id == selected
	var open := Skins.unlocked(id, data)
	Ink.frame(self, rect, Ink.SEAL if on or _hot("Skin_" + id) else Ink.FRAME, Color("efe0ba") if on else Ink.TILE, 4.0 if on else 2.0)
	if _faces[id][open]: draw_texture_rect(_faces[id][open], Rect2(rect.position + Vector2(4, 4), CARD - Vector2(8, 8)), false)
	if not open:
		var at := rect.position + Vector2(CARD.x - 36, 12)
		draw_rect(Rect2(at - Vector2(4, 4), Vector2(32, 36)), Ink.TILE)
		draw_arc(at + Vector2(12, 11), 7.0, PI, TAU, 12, Ink.INK, 4.0)
		draw_rect(Rect2(at + Vector2(1, 11), Vector2(22, 16)), Ink.INK)
	elif id == worn:      # selo de papel no canto: a pintura não esconde a marca
		draw_rect(Rect2(rect.position + Vector2(CARD.x - 34, 4), Vector2(30, 30)), Color("efe0ba"))
		Ink.diamond(self, rect.position + Vector2(CARD.x - 20, 20), 8, Ink.SEAL)


## Plaquinha de botão: cheia quando está ligada, só moldura quando não.
func _tablet(rect: Rect2, label: String, filled: bool, hot: bool, color: Color) -> void:
	if filled: draw_rect(rect, color.lightened(.12) if hot else color)
	Ink.frame(self, rect, Ink.SEAL if hot else Ink.FRAME, Color(0, 0, 0, 0) if filled else Ink.TILE)
	Ink.text(self, _factor, label, Vector2(rect.position.x, rect.position.y + 13), Ink.BODY, Ink.SEAL_LIGHT if filled else Ink.INK, false, 1, rect.size.x)
