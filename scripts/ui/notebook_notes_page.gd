extends Control
## Página "Anotações" do caderno (22/12/2026): o diário do Senu. À esquerda, as entradas do
## capítulo (as ainda trancadas aparecem como páginas em branco; as novas, com um losango de
## lacre); à direita, a entrada escolhida, escrita por ele, às vezes com um esboço e notas na
## margem. Textos e condições em senu_notes.gd. Desenho no design de 1920 × 1080 (notebook_ink.gd).
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const Notes = preload("res://scripts/ui/senu_notes.gd")
const PaperScroll = preload("res://scripts/ui/notebook_scroll.gd")
const LEFT_X := 316.0
const RIGHT_X := 1016.0
const COLUMN := 572.0
const LIST_TOP := 252.0
const ROW := 70.0
const BLANK_ROW := 40.0
## Com muitas entradas, cada linha fica só com o título.
const TIGHT_ROW := 46.0
const FOOT := 72.0
const TOP := 84.0
const PAGE_BOTTOM := 860.0
## Entrelinhas aceitas, da mais folgada à mais justa: a entrada usa a primeira que cabe na página.
const LINES := [42.0, 40.0, 38.0, 36.0]
const SKETCH := Vector2(200, 96)
const MARGIN_LINE := 34.0
const INDIGO := Color("4a4f6a")
const RED := Color("9a3a26")
const PLACE := Color("6e5536")
const BLANK := Color("7a6142")
var book: Control
var selected_id := ""
## Entradas liberadas, na ordem do capítulo, e as que eram novas quando a página abriu.
var entries: Array[Dictionary] = []
var _blanks := 0
var _row := ROW
var _fresh := {}
var _rows: Dictionary = {}
var _factor := 1.0
var _sketches := {}
var _entry_scroll: ScrollContainer

func configure(owner_book: Control) -> void:
	book = owner_book
	_factor = book._ui_scale
	name = "NotebookNotesPage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(960, 540) * _factor
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var data: Dictionary = book.game.store.data
	for entry in Notes.ENTRIES:
		if not Notes.unlocked(entry, data): continue
		entries.append(Notes.written(entry, data))
		if not Notes.is_read(entry, data): _fresh[entry["id"]] = true
	_blanks = Notes.blanks(data)
	if entries.size() * ROW + _blanks * BLANK_ROW + (FOOT if _blanks > 0 else 0.0) > PAGE_BOTTOM - LIST_TOP: _row = TIGHT_ROW
	for index in range(entries.size()):
		var entry := entries[index]
		var id: String = entry["id"]
		var row := Button.new()
		row.name = "Note_" + id
		row.tooltip_text = str(entry["title"])
		_place(row, Rect2(LEFT_X, LIST_TOP + index * _row, COLUMN, _row - 2))
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.mouse_entered.connect(queue_redraw)
		row.mouse_exited.connect(queue_redraw)
		row.pressed.connect(func(): select_note(id))
		row.focus_entered.connect(func(): select_note(id))
		add_child(row)
		_rows[id] = row
	_entry_scroll = PaperScroll.new()
	_entry_scroll.setup("NoteEntryScroll", Rect2(RIGHT_X, TOP, COLUMN, PAGE_BOTTOM - TOP), _factor, _paint_entry)
	add_child(_entry_scroll)
	if entries.is_empty(): return
	# Abre na primeira entrada nova; sem novas, na última escrita (ou na que estava aberta).
	var start := str(book.hud.get("_book_note_selected"))
	if not _rows.has(start): start = str(entries[entries.size() - 1]["id"])
	for entry in entries:
		if _fresh.has(entry["id"]):
			start = entry["id"]
			break
	select_note(start)

func _place(control: Control, design: Rect2) -> void:
	control.position = design.position * .5 * _factor
	control.size = design.size * .5 * _factor
	control.set_meta("design_rect", design)

## Mostra a entrada e a marca como lida (o losango some na próxima vez que o caderno abrir).
func select_note(id: String) -> void:
	if not _rows.has(id): return
	if id != selected_id: _entry_scroll.refresh(true)
	selected_id = id
	book.hud.set("_book_note_selected", id)
	var entry := _entry(id)
	if not entry.is_empty(): Notes.mark_read(entry, book.game.store.data)
	_entry_scroll.refresh()
	queue_redraw()

func _entry(id: String) -> Dictionary:
	for entry in entries:
		if entry["id"] == id: return entry
	return {}

func _draw() -> void:
	if book == null: return
	Ink.begin(self, _factor)
	var right := LEFT_X + COLUMN
	Ink.page_title(self, _factor, "ANOTAÇÕES", "O que Senu escreveu pelo caminho.", Vector2(LEFT_X, 80), right)
	Ink.heading(self, _factor, Ink.fitting(self, _factor, [Notes.CHAPTER.to_upper(), Notes.CHAPTER.get_slice(" · ", 0).to_upper()], COLUMN), Vector2(LEFT_X, 208), right, Ink.INK)
	var y := LIST_TOP
	for index in range(entries.size() + _blanks):
		if index >= entries.size():
			# As páginas ainda trancadas ocupam uma linha só.
			draw_rect(Rect2(LEFT_X, y + BLANK_ROW - 2, COLUMN, 2), Color(.55, .42, .26, .30))
			Ink.text(self, _factor, "· · ·  página ainda em branco", Vector2(LEFT_X + 12, y + 3), Ink.BODY, BLANK)
			y += BLANK_ROW
			continue
		var rect := Rect2(LEFT_X, y, COLUMN, _row - 2)
		var tight := _row < ROW
		y += _row
		var entry := entries[index]
		var row: Button = _rows[entry["id"]]
		if entry["id"] == selected_id: Ink.frame(self, rect, INDIGO, Color(INDIGO, .12))
		elif row.is_hovered() or row.has_focus(): Ink.frame(self, rect, Ink.RULE, Color(.47, .33, .16, .08))
		else: draw_rect(Rect2(rect.position.x, rect.end.y - 2, rect.size.x, 2), Color(.55, .42, .26, .30))
		Ink.text(self, _factor, str(entry["numeral"]), Vector2(rect.position.x + 12, rect.position.y + (5.0 if tight else 18.0)), Ink.BODY, Ink.NOTE, true)
		Ink.text(self, _factor, str(entry["title"]), Vector2(rect.position.x + 84, rect.position.y + (5.0 if tight else 1.0)), Ink.BODY, Ink.INK)
		if not tight: Ink.text(self, _factor, str(entry["place"]), Vector2(rect.position.x + 84, rect.position.y + 33), Ink.BODY, PLACE)
		if _fresh.has(entry["id"]) and entry["id"] != selected_id: Ink.diamond(self, Vector2(rect.end.x - 22, rect.get_center().y), 9, RED)
	# Com o capítulo completo não há mais páginas a surgir.
	if _blanks > 0:
		Ink.paragraph(self, _factor, "Novas páginas surgem ao explorar, conversar e vencer guardiões.", Vector2(LEFT_X, y + 8), COLUMN, Ink.BODY, Ink.NOTE, 36)
	if _entry_scroll != null: Ink.scroll_mark(self, _entry_scroll.get_meta("design_rect"), _entry_scroll)

## A entrada escolhida, desenhada na coluna que rola (origem em RIGHT_X, TOP).
func _paint_entry(page: Control) -> float:
	var entry := _entry(selected_id)
	if entry.is_empty(): return 0.0
	var numeral := str(entry["numeral"])
	var numeral_w := Ink.width(page, _factor, numeral, Ink.BODY, true) + 14.0 if numeral != "" else 0.0
	var place := "%s · %s" % [entry["place"], entry["moment"]]
	# O numeral já está na lista: sai quando o lugar e o momento precisam da linha toda.
	if numeral_w + Ink.width(page, _factor, place.to_upper(), Ink.BODY) > COLUMN: numeral_w = 0.0
	else: Ink.text(page, _factor, numeral, Vector2.ZERO, Ink.BODY, Ink.NOTE, true)
	Ink.heading(page, _factor, Ink.fitting(page, _factor, [place.to_upper(), str(entry["place"]).to_upper()], COLUMN - numeral_w), Vector2(numeral_w, 0), COLUMN)
	var y := 38.0
	for line in Ink.wrap_lines(page, _factor, str(entry["title"]), COLUMN, Ink.TITLE, true):
		Ink.text(page, _factor, line, Vector2(0, y), Ink.TITLE, Ink.INK, true)
		y += 50.0
	var sketch := _sketch_of(entry)
	# Respiro entre o título e o texto, enquanto a entrelinha justa ainda couber.
	var air := 10.0
	if y + air + _body(page, entry, 0, LINES[LINES.size() - 1], false) + (0.0 if sketch == null else _margin_height(entry) + 4.0) > PAGE_BOTTOM - TOP: air = 2.0
	y += air
	var below := 0.0 if sketch == null else _margin_height(entry) + 4.0
	var leading: float = LINES[LINES.size() - 1]
	for option: float in LINES:
		if y + _body(page, entry, y, option, false) + below <= PAGE_BOTTOM - TOP:
			leading = option
			break
	y += _body(page, entry, y, leading, true)
	if sketch != null: y = _draw_sketch(page, entry, sketch, y + 4.0)
	return y

## Onde termina o que a entrada escolhida desenhou, em D (a página vai até 860).
func entry_bottom() -> float:
	return TOP + _entry_scroll.bottom if _entry_scroll != null else 0.0

## Os parágrafos da entrada; com `ink` falso só mede. Devolve a altura.
func _body(page: Control, entry: Dictionary, top: float, leading: float, ink: bool) -> float:
	var y := top
	for index in range(entry["text"].size()):
		if index > 0: y += 10.0
		y = _rich(page, Notes.words(entry["text"][index]), y, leading, ink)
	return y - top

## Escreve as palavras com estilo, quebrando linhas; devolve o y logo abaixo do texto.
func _rich(page: Control, words: Array, top: float, leading: float, ink: bool) -> float:
	var space := Ink.width(page, _factor, "a a", Ink.BODY) - Ink.width(page, _factor, "aa", Ink.BODY)
	var x := 0.0
	var y := top
	for item in words:
		var word: String = item[0]
		var style: String = item[1]
		var w := Ink.width(page, _factor, word, Ink.BODY)
		if x > 0.0 and x + w > COLUMN:
			x = 0.0
			y += leading
		if ink:
			var color := Ink.INK
			if style == "quote": color = Ink.SEAL
			elif style == "struck": color = Ink.FRAME
			Ink.text(page, _factor, word, Vector2(x, y), Ink.BODY, color)
			if style == "struck": page.draw_rect(Rect2(x - 1, y + 17, w + 2, 3), Ink.FRAME)
		x += w + space
	return y + leading

func _sketch_of(entry: Dictionary) -> Texture2D:
	if not entry.has("sketch"): return null
	var path := str(entry["sketch"])
	if not _sketches.has(path): _sketches[path] = load(path) if ResourceLoader.exists(path) else null
	return _sketches[path]

## Altura das notas de margem; a linha vazia é só um respiro.
func _margin_height(entry: Dictionary) -> float:
	var height := 0.0
	for note in entry.get("margin", []): height += MARGIN_LINE if str(note[0]) != "" else 8.0
	return maxf(SKETCH.y, height)

func _draw_sketch(page: Control, entry: Dictionary, texture: Texture2D, top: float) -> float:
	var height := _margin_height(entry)
	Ink.icon(page, _factor, texture, Vector2(SKETCH.x * .5, top + height * .5), SKETCH.x)
	var y := top
	for note in entry.get("margin", []):
		if str(note[0]) == "":
			y += 8.0
			continue
		Ink.text(page, _factor, str(note[0]), Vector2(SKETCH.x + 24, y), Ink.BODY, RED if note[1] == "red" else Ink.NOTE)
		y += MARGIN_LINE
	return top + height
