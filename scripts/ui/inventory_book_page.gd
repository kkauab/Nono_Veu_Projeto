extends RefCounted
const Catalog = preload("res://scripts/economy/inventory_catalog.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Style = preload("res://scripts/ui/notebook_style.gd")
static var _icons := {}
## Ícones v1: pixel art feita para o inventário (gerador em tools/icones_v1).
## Itens têm 32 px; armas têm 32 px na casa e 64 px na prévia ampliada.
const ICONS_V1 := "res://assets/ui/icones_v1/"
const ICON_FILES := {
	"khopesh": "armas/khopesh_discipulo_32", "daggers": "armas/adagas_discipulo_32",
	"balsamo": "itens/balsamo", "mirra": "itens/mirra", "jarro_mirra": "itens/jarro_mirra",
	"pedra_amolar": "itens/pedra_amolar", "tempera": "itens/tempera", "tenaz": "itens/tenaz",
	"tempera_khopesh": "itens/tempera_khopesh", "tempera_adagas": "itens/tempera_adagas",
	"amuleto": "itens/amuleto", "sandalias": "itens/sandalias", "mapa": "itens/mapa", "pena": "itens/pena",
	"escala": "itens/escala", "cordao": "itens/cordao", "rede": "itens/rede", "fragmento": "itens/fragmento",
	"selo_voz": "itens/selo_voz", "selo_mare": "itens/selo_mare", "selo_ceu": "itens/selo_ceu",
	"key_spear": "armas/chave_lanca_32",
	# Estágios II e III das famílias de armas (fase 3; tools/icones_v1/gerar_estagios_armas.py).
	"khopesh_bronze": "armas/khopesh_bronze_32", "khopesh_lendaria": "armas/khopesh_lendaria_32",
	"adagas_lapis": "armas/adagas_lapis_32", "adagas_nono_veu": "armas/adagas_nono_veu_32",
	# Glifos de inscrição (fase 4; tools/icones_v1/gerar_glifos.py), 16 px ampliados para 32.
	"glifo_sekhmet": "glifos/glifo_sekhmet_32", "glifo_hapi": "glifos/glifo_hapi_32",
	"glifo_thoth": "glifos/glifo_thoth_32", "glifo_apep": "glifos/glifo_apep_32",
	# Nomes anteriores continuam válidos para quem ainda os usa.
	"jar": "itens/jarro_mirra", "tool": "itens/tempera", "amulet": "itens/amuleto", "sandals": "itens/sandalias",
	"map": "itens/mapa", "feather": "itens/pena", "scroll": "itens/escala", "cord": "itens/cordao",
	"fragment": "itens/fragmento", "seal": "itens/selo_voz"
}
const LARGE_ICON_FILES := {"khopesh": "armas/khopesh_discipulo", "daggers": "armas/adagas_discipulo", "key_spear": "armas/chave_lanca",
	"khopesh_bronze": "armas/khopesh_bronze", "khopesh_lendaria": "armas/khopesh_lendaria", "adagas_lapis": "armas/adagas_lapis", "adagas_nono_veu": "armas/adagas_nono_veu"}
## Armas em 48 px, centradas pelo contorno: enchem a casa do inventário sem ficar num canto.
const MEDIUM_ICON_FILES := {"khopesh": "armas/khopesh_discipulo_48", "daggers": "armas/adagas_discipulo_48", "key_spear": "armas/chave_lanca_48",
	"khopesh_bronze": "armas/khopesh_bronze_48", "khopesh_lendaria": "armas/khopesh_lendaria_48", "adagas_lapis": "armas/adagas_lapis_48", "adagas_nono_veu": "armas/adagas_nono_veu_48"}

## Caderno v2 (16/12/2026): página desenhada no design de 1920 × 1080 (notebook_ink.gd). Os filtros,
## as casas e o botão de equipar continuam sendo botões (clique, foco, teclado); o desenho vem de
## draw_page(), chamado pelo _draw do caderno.
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const PaperScroll = preload("res://scripts/ui/notebook_scroll.gd")
const TOP := 84.0
const FILTERS_Y := 254.0
const ACTIONS_Y := 800.0
const LEFT_X := 316.0
const RIGHT_X := 1016.0
const COLUMN := 572.0
const GRID_TOP := 314.0
const FOOT_Y := 818.0
const CELL := 84.0
const GAP := 13.0
const GRID_ROWS := 5
const RUST := Color("7d4a2c")

static func _place(book: Control, control: Control, design: Rect2) -> void:
	control.position = design.position * .5 * book._ui_scale
	control.size = design.size * .5 * book._ui_scale
	control.set_meta("design_rect", design)

static func _blank(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func build(book: Control) -> void:
	var game = book.game
	var data: Dictionary = game.store.data
	var items := Catalog.entries(data, game.player.weapons)
	var filter := str(book.hud.get("_book_inventory_filter"))
	if filter not in Catalog.FILTERS: filter = "Todos"
	book.hud.set("_book_inventory_filter", filter)
	var visible := Catalog.filtered(items, filter)
	book.set_meta("inventory_entries", visible)
	book.set_meta("inventory_filter", filter)
	book.set_meta("inventory_slots", {})
	# Os cinco filtros dividem a coluna: a sobra vira margem igual em volta de cada nome.
	var names_w := 0.0
	for category in Catalog.FILTERS: names_w += Ink.width(book, book._ui_scale, str(category), Ink.BODY)
	# Em 1440p a letra cresce mais que a página: "Fragmentos" vira "Nous", o que ele guarda.
	var short := names_w + 56.0 > COLUMN
	if short: names_w += Ink.width(book, book._ui_scale, "Nous", Ink.BODY) - Ink.width(book, book._ui_scale, "Fragmentos", Ink.BODY)
	var padding := maxf(6.0, (COLUMN - names_w - 4.0 * (Catalog.FILTERS.size() - 1)) / Catalog.FILTERS.size())
	var x := LEFT_X
	for i in range(Catalog.FILTERS.size()):
		var category: String = Catalog.FILTERS[i]
		var label := "Nous" if short and category == "Fragmentos" else category
		var width := Ink.width(book, book._ui_scale, label, Ink.BODY) + padding
		var action := Button.new()
		action.set_meta("filter_label", label)
		action.name = "InventoryFilter_" + category
		action.tooltip_text = category
		_blank(action)
		_place(book, action, Rect2(x, FILTERS_Y, width, 46))
		action.pressed.connect(func(): _filter(book, category))
		action.mouse_entered.connect(book.queue_redraw)
		action.mouse_exited.connect(book.queue_redraw)
		book.add_child(action)
		x += width + 4.0
	var scroll := ScrollContainer.new()
	scroll.name = "InventorySlotsScroll"
	_place(book, scroll, Rect2(LEFT_X, GRID_TOP, COLUMN, GRID_ROWS * (CELL + GAP) - GAP))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): book.queue_redraw())
	book.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "InventoryGrid"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", roundi(GAP * .5 * book._ui_scale))
	grid.add_theme_constant_override("v_separation", roundi(GAP * .5 * book._ui_scale))
	scroll.add_child(grid)
	# O desenho lê as casas já arrumadas pela grade.
	grid.sort_children.connect(book.queue_redraw)
	var slots: Dictionary = book.get_meta("inventory_slots")
	for i in range(maxi(18, ceili(visible.size() / 6.0) * 6)):
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(CELL, CELL) * .5 * book._ui_scale
		_blank(slot)
		grid.add_child(slot)
		if i >= visible.size():
			slot.disabled = true
			slot.mouse_default_cursor_shape = Control.CURSOR_ARROW
			continue
		var entry: Dictionary = visible[i]
		var id: String = entry["id"]
		slot.name = "InventorySlot_" + id
		slot.tooltip_text = str(entry["name"])
		slot.set_meta("inventory_entry", entry)
		slot.pressed.connect(func(): select_item(book, id))
		slot.focus_entered.connect(func(): select_item(book, id))
		slot.mouse_entered.connect(book.queue_redraw)
		slot.mouse_exited.connect(book.queue_redraw)
		slots[id] = slot
	var detail := Control.new()
	detail.name = "InventoryDetail"
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(detail)
	var text := PaperScroll.new()
	text.setup("InventoryDetailScroll", Rect2(RIGHT_X, TOP, COLUMN, 860.0 - TOP), book._ui_scale, _paint_detail.bind(book))
	book.add_child(text)
	book.move_child(text, detail.get_index())
	var chosen := str(book.hud.get("_book_inventory_selected"))
	if not slots.has(chosen): chosen = "" if visible.is_empty() else str(visible[0]["id"])
	book.set_meta("inventory_selected", {})
	if not chosen.is_empty(): select_item(book, chosen)

static func _filter(book: Control, category: String) -> void:
	book.hud.set("_book_inventory_filter", category)
	book.hud._build_controls()

static func select_item(book: Control, id: String) -> void:
	var entries: Array = book.get_meta("inventory_entries", [])
	var selected := {}
	for entry in entries:
		if str(entry["id"]) == id: selected = entry; break
	if selected.is_empty(): return
	book.hud.set("_book_inventory_selected", id)
	book.set_meta("inventory_selected", selected)
	# As armas têm botões no pé da página; o texto para antes deles.
	var text := book.get_node("InventoryDetailScroll")
	text.place(Rect2(RIGHT_X, TOP, COLUMN, (ACTIONS_Y - 12.0 if selected["kind"] == "weapon" else 860.0) - TOP))
	text.refresh(true)
	var detail: Control = book.get_node("InventoryDetail")
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	if selected["kind"] == "weapon":
		var equipped := bool(selected.get("equipped", false))
		var half := (COLUMN - 12.0) * .5
		var equip := Button.new()
		equip.name = "InventoryEquip"
		equip.tooltip_text = "Equipada" if equipped else "Equipar"
		_blank(equip)
		_place(book, equip, Rect2(RIGHT_X, ACTIONS_Y, half, 56))
		equip.disabled = equipped
		equip.pressed.connect(func(): _equip(book, selected))
		equip.mouse_entered.connect(book.queue_redraw)
		equip.mouse_exited.connect(book.queue_redraw)
		detail.add_child(equip)
		var sheet := Button.new()
		sheet.name = "InventoryOpenSheet"
		sheet.tooltip_text = "Ver na ficha do Senu"
		_blank(sheet)
		_place(book, sheet, Rect2(RIGHT_X + half + 12, ACTIONS_Y, half, 56))
		sheet.pressed.connect(func(): book.hud.show_overlay("pause"))
		sheet.mouse_entered.connect(book.queue_redraw)
		sheet.mouse_exited.connect(book.queue_redraw)
		detail.add_child(sheet)
	book.queue_redraw()

static func _equip(book: Control, selected: Dictionary) -> void:
	var game = book.game
	if game.player.equip_weapon(int(selected["weapon_index"])):
		game.store.data["equipped"] = str(selected["id"])
		if game.has_method("_stats_changed"): game.call("_stats_changed")
		elif game.has_method("_apply_upgrades"): game.call("_apply_upgrades", false)
		if game.has_method("_save"): game.call("_save")
		book.hud._build_controls()

static func _rect_of(book: Control, control: Control) -> Rect2:
	var rect := control.get_global_rect()
	var origin := book.get_global_rect().position
	return Rect2((rect.position - origin) / (.5 * book._ui_scale), rect.size / (.5 * book._ui_scale))

static func _dashed(book: Control, rect: Rect2, color: Color) -> void:
	var x := rect.position.x
	while x < rect.end.x:
		book.draw_rect(Rect2(x, rect.position.y, minf(6, rect.end.x - x), 2), color)
		book.draw_rect(Rect2(x, rect.end.y - 2, minf(6, rect.end.x - x), 2), color)
		x += 10
	var y := rect.position.y
	while y < rect.end.y:
		book.draw_rect(Rect2(rect.position.x, y, 2, minf(6, rect.end.y - y)), color)
		book.draw_rect(Rect2(rect.end.x - 2, y, 2, minf(6, rect.end.y - y)), color)
		y += 10

static func _ink_button(book: Control, button: Button, label: String, strong: bool) -> void:
	var rect: Rect2 = button.get_meta("design_rect")
	var hot := button.is_hovered() or button.has_focus()
	if button.disabled:
		Ink.frame(book, rect, Color("5e4423"), Color(.43, .29, .12, .26))
	elif strong:
		book.draw_rect(Rect2(rect.position + Vector2(0, 4), rect.size), Color("3f1b10"))
		Ink.frame(book, rect, Color("c49a5c") if hot else Color("3f1b10"), Color("86412b") if hot else Ink.SEAL)
	else:
		book.draw_rect(Rect2(rect.position + Vector2(0, 2), rect.size), Ink.FRAME)
		Ink.frame(book, rect, Color("5e4423") if hot else Ink.FRAME, Color(.48, .32, .13, .22) if hot else Color("d6c39b"))
	Ink.text(book, book._ui_scale, label, Vector2(rect.position.x, rect.get_center().y - 16), Ink.BODY, Ink.SEAL_LIGHT if strong and not button.disabled else Ink.INK, false, 1, rect.size.x)

## Desenho da página (chamado no _draw do caderno, já em D).
static func draw_page(book: Control) -> void:
	var ui: float = book._ui_scale
	var data: Dictionary = book.game.store.data
	var right := LEFT_X + COLUMN
	Ink.page_title(book, ui, "INVENTÁRIO", "O que a jornada deixou nas mãos.", Vector2(LEFT_X, 80), right)
	# Bolsa: óbolos e Nous livres.
	Ink.diamond(book, Vector2(LEFT_X + 14, 224), 13, Color("b6975f"))
	Ink.diamond(book, Vector2(LEFT_X + 14, 224), 7, Color("e8d6a0"))
	var coins_w := Ink.text(book, ui, "%d óbolos" % Economy.coins(data), Vector2(LEFT_X + 38, 208), Ink.BODY)
	var nous_x := LEFT_X + 38 + coins_w + 36
	Ink.icon(book, ui, icon_texture("fragmento"), Vector2(nous_x + 14, 224), 32)
	Ink.text(book, ui, "%d Nous livres" % int(data.get("fragments", 0)), Vector2(nous_x + 40, 208), Ink.BODY)
	# Filtros.
	var filter := str(book.get_meta("inventory_filter", "Todos"))
	for category in Catalog.FILTERS:
		var button := book.get_node_or_null("InventoryFilter_" + str(category)) as Button
		if button == null: continue
		var rect: Rect2 = button.get_meta("design_rect")
		var hot := button.is_hovered() or button.has_focus()
		if category == filter: Ink.frame(book, rect, Color("5e4423"), Color(.43, .29, .12, .26))
		else: Ink.frame(book, rect, Color("5e4423") if hot else Ink.RULE, Color(.47, .33, .16, .10) if hot else Color(0, 0, 0, 0))
		Ink.text(book, ui, str(button.get_meta("filter_label", category)), Vector2(rect.position.x, rect.position.y + 7), Ink.BODY, Ink.INK, false, 1, rect.size.x)
	# Casas.
	var selected: Dictionary = book.get_meta("inventory_selected", {})
	var scroll := book.get_node_or_null("InventorySlotsScroll") as ScrollContainer
	if scroll != null:
		var view: Rect2 = scroll.get_meta("design_rect")
		for slot in scroll.get_node("InventoryGrid").get_children():
			var rect := _rect_of(book, slot)
			if rect.position.y < view.position.y - 1 or rect.end.y > view.end.y + 1: continue
			if not slot.has_meta("inventory_entry"):
				_dashed(book, rect, Color("c2aa7f"))
				continue
			var entry: Dictionary = slot.get_meta("inventory_entry")
			var chosen: bool = not selected.is_empty() and str(selected["id"]) == str(entry["id"])
			var hot: bool = slot.is_hovered() or slot.has_focus()
			if chosen:
				Ink.frame(book, rect, RUST, Color(.49, .29, .17, .16))
				Ink.frame(book, rect.grow(-4), RUST, Color(0, 0, 0, 0))
			else:
				Ink.frame(book, rect, Color("5e4423") if hot else Ink.RULE, Color(.47, .33, .16, .14 if hot else .07))
			Ink.icon(book, ui, icon_for_side(str(entry["icon"]), 56), rect.get_center(), 64)
			if int(entry["count"]) > 1:
				var count := str(entry["count"])
				_marked(book, ui, count, Vector2(rect.end.x - 6 - Ink.width(book, ui, count, Ink.BODY), rect.end.y - 34), Ink.INK)
			if bool(entry.get("equipped", false)):
				_marked(book, ui, "E", rect.position + Vector2(8, 2), RUST)
		Ink.scroll_mark(book, view, scroll)
		var entries: Array = book.get_meta("inventory_entries", [])
		Ink.text(book, ui, "E · equipada", Vector2(LEFT_X, FOOT_Y), Ink.BODY, Ink.NOTE)
		var records := "%d registros" % entries.size()
		Ink.text(book, ui, records, Vector2(right - Ink.width(book, ui, records, Ink.BODY), FOOT_Y), Ink.BODY, Ink.NOTE)
	var detail := book.get_node_or_null("InventoryDetail")
	if detail == null: return
	var text := book.get_node_or_null("InventoryDetailScroll") as ScrollContainer
	if text != null: Ink.scroll_mark(book, text.get_meta("design_rect"), text)
	var equip := detail.get_node_or_null("InventoryEquip") as Button
	if equip != null: _ink_button(book, equip, "Equipada" if equip.disabled else "Equipar", not equip.disabled)
	var sheet := detail.get_node_or_null("InventoryOpenSheet") as Button
	if sheet != null: _ink_button(book, sheet, "Ver na ficha", false)

## Marca sobre o ícone da casa, com contorno de papel para não se perder nas cores dele.
static func _marked(book: Control, ui: float, value: String, at: Vector2, color: Color) -> void:
	for offset in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
		Ink.text(book, ui, value, at + offset, Ink.BODY, Color("e4d4ae"), true)
	Ink.text(book, ui, value, at, Ink.BODY, color, true)

## Nome de arma ou item em 48 px, em até duas linhas; mais comprido que isso, em 32. Devolve a altura.
static func draw_name(canvas: CanvasItem, ui: float, value: String, at: Vector2, room: float) -> float:
	var large := Ink.wrap_lines(canvas, ui, value, room, Ink.TITLE, true)
	var fits := large.size() <= 2
	for line in large: fits = fits and Ink.width(canvas, ui, line, Ink.TITLE, true) <= room
	if fits: return Ink.paragraph(canvas, ui, value, at, room, Ink.TITLE, Ink.INK, 50, true)
	return Ink.paragraph(canvas, ui, value, at, room, Ink.BODY, Ink.INK, 38, true)

## O objeto escolhido, na coluna que rola (origem em RIGHT_X, TOP).
static func _paint_detail(canvas: Control, book: Control) -> float:
	var ui: float = book._ui_scale
	var selected: Dictionary = book.get_meta("inventory_selected", {})
	if selected.is_empty():
		Ink.heading(canvas, ui, "Inventário", Vector2.ZERO, COLUMN)
		Ink.text(canvas, ui, "Ainda em branco", Vector2(0, 40), Ink.TITLE, Ink.INK, true)
		return 104.0 + Ink.paragraph(canvas, ui, "Nenhum objeto desta categoria foi encontrado. As descobertas da jornada ocuparão estes espaços.", Vector2(0, 104), COLUMN)
	var weapon: bool = selected["kind"] == "weapon"
	var equipped := bool(selected.get("equipped", false))
	Ink.heading(canvas, ui, str(selected["category"]) + (" · equipada" if equipped else ""), Vector2.ZERO, COLUMN)
	var holder := Rect2(0, 48, 152, 152)
	Ink.frame(canvas, holder, Ink.FRAME)
	Ink.icon(canvas, ui, icon_for_side(str(selected["icon"]), 144), holder.get_center(), 144)
	var x := holder.end.x + 22
	var y := 50.0 + draw_name(canvas, ui, str(selected["name"]), Vector2(x, 50), COLUMN - x)
	var subtitle := str(selected.get("power", "")) if weapon else str(selected.get("note", ""))
	if subtitle != "": y += 6.0 + Ink.paragraph(canvas, ui, subtitle, Vector2(x, y + 6), COLUMN - x, Ink.BODY, Ink.NOTE, 38)
	y = maxf(y, holder.end.y) + 22.0
	y += Ink.paragraph(canvas, ui, str(selected["description"]), Vector2(0, y), COLUMN, Ink.BODY, Ink.INK)
	y += 16.0
	for stat in selected.get("stats", []):
		var text := str(stat)
		var cut := text.find(": ")
		if cut > 0: y += Ink.ledger(canvas, ui, text.left(cut), text.substr(cut + 2), Vector2(0, y), COLUMN) + 4.0
		else: y += Ink.paragraph(canvas, ui, text, Vector2(0, y), COLUMN) + 4.0
	book.set_meta("inventory_detail_bottom", TOP + y)
	return y

static func _icon(parent: Node, id: String, rect: Rect2, factor: float) -> TextureRect:
	var view := TextureRect.new()
	view.position = rect.position * factor
	view.size = rect.size * factor
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A prévia grande usa a arma em 64 px quando ela cabe inteira; a casa, a de 48 px.
	view.texture = icon_for_side(id, minf(rect.size.x, rect.size.y) * factor)
	if view.texture != null and view.texture.resource_path.ends_with(".svg"):
		view.self_modulate = Color(.42, .30, .18)
	# Na prévia, itens (32 px) e armas (64 px) chegam ao mesmo tamanho: 96 unidades.
	fit_pixel_icon(view, Rect2(rect.position * factor, rect.size * factor), 96.0 * factor)
	parent.add_child(view)
	return view

## Ícones v1 só crescem em múltiplos inteiros, centrados na área: os pixels
## ficam todos do mesmo tamanho. Outras texturas mantêm o ajuste proporcional.
static func fit_pixel_icon(view: TextureRect, area: Rect2, max_side: float = INF) -> void:
	var texture := view.texture
	if texture == null or not texture.resource_path.begins_with(ICONS_V1): return
	var native := Vector2(texture.get_width(), texture.get_height())
	var room := Vector2(minf(area.size.x, max_side), minf(area.size.y, max_side))
	var scale := floorf(minf(room.x / native.x, room.y / native.y))
	if scale < 1.0: return
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.size = native * scale
	view.position = (area.position + (area.size - view.size) * .5).floor()

## Versão do ícone que melhor preenche um lado de `side` pixels de tela.
static func icon_for_side(id: String, side: float) -> Texture2D:
	if side >= 64.0: return icon_texture(id, true)
	if side >= 48.0 and MEDIUM_ICON_FILES.has(id):
		var path: String = ICONS_V1 + MEDIUM_ICON_FILES[id] + ".png"
		if not _icons.has(path) and ResourceLoader.exists(path): _icons[path] = load(path) as Texture2D
		if _icons.has(path): return _icons[path]
	return icon_texture(id)

static func icon_texture(id: String, large: bool = false) -> Texture2D:
	var file: String = str(LARGE_ICON_FILES.get(id, "")) if large else ""
	if file.is_empty(): file = str(ICON_FILES.get(id, ""))
	if not file.is_empty():
		var key := "v1:" + file
		if _icons.has(key): return _icons[key]
		var v1_path := ICONS_V1 + file + ".png"
		if ResourceLoader.exists(v1_path):
			_icons[key] = load(v1_path) as Texture2D
			return _icons[key]
	if _icons.has(id): return _icons[id]
	if id=="key_spear":
		_icons[id]=load("res://assets/ui/gatekeeper_key_spear.png") as Texture2D
		return _icons[id]
	if id in ["khopesh", "daggers"]:
		# These isolated equipment cels are the blades actually drawn in Senu's
		# hands. Cropping alpha keeps the game pixels, rather than enlarging SVG UI art.
		var equipment_plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/senu_shared_v6_manifest.json"))
		var category := "espada" if id == "khopesh" else "leve"
		var equipment: Dictionary = equipment_plan["equipment"][category]
		var values: Array = equipment_plan["frame_regions"][int(equipment["frame"])]
		var frame_region := Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3]))
		var equipment_atlas: Texture2D = load(str(equipment_plan["texture"])) as Texture2D
		var equipment_image := equipment_atlas.get_image()
		if equipment_image.is_compressed(): equipment_image.decompress()
		var blade_bounds := equipment_image.get_region(frame_region).get_used_rect()
		var blade := AtlasTexture.new()
		blade.atlas = equipment_atlas
		blade.region = Rect2(frame_region.position + blade_bounds.position, blade_bounds.size)
		blade.filter_clip = true
		_icons[id] = blade
		return blade
	# Reuse the same sprite frames that appear in the port and its interiors.
	var atlas_names := {"jar": "amphora", "tool": "anvil", "chest": "chest_closed", "map": "easel", "scroll": "easel", "cord": "cords"}
	if atlas_names.has(id):
		var manifest_path := "res://assets/world/interiors_v4_manifest.json"
		if FileAccess.file_exists(manifest_path):
			var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
			var entry: Dictionary = plan["sprites"].get(atlas_names[id], {})
			if not entry.is_empty():
				var atlas: Texture2D = load(str(plan["texture"])) as Texture2D
				var frame := int(entry["frames"][0])
				var columns := int(plan["columns"])
				var cell := Vector2i(int(plan["canvas"][0]), int(plan["canvas"][1]))
				var origin := Vector2i(frame % columns, frame / columns) * cell
				var image := atlas.get_image()
				if image.is_compressed(): image.decompress()
				var used := image.get_region(Rect2i(origin, cell)).get_used_rect()
				var result := AtlasTexture.new()
				result.atlas = atlas
				result.region = Rect2(origin + used.position, used.size)
				_icons[id] = result
				return result
	# These UI symbols already belong to the game; no new illustrated item style.
	var symbol := "hud_diamond.svg" if id in ["fragment", "seal", "amulet"] else "hud_inventory.svg"
	_icons[id] = load("res://assets/ui/" + symbol) as Texture2D
	return _icons[id]
