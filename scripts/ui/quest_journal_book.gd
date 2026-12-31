extends Control
## The notebook is a view over the saved quests. Selecting a page never mutates
## progress, awards rewards, or invents completed objectives.
const Quests = preload("res://scripts/world/port_quests.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const PaperScroll = preload("res://scripts/ui/notebook_scroll.gd")
const Inventory = preload("res://scripts/ui/inventory_book_page.gd")
const CatacombsPlan = preload("res://scripts/world/catacombs_layout.gd")
const PAPER := Color("d9c6a0")
const INK := Color("30291e")
const FADED := Color("77664a")
const GOLD := Color("b6975f")
const BOOK_RECT := Rect2(65, 25, 850, 480)
const BOOK_IMAGE := "res://assets/ui/quest_journal_v1.png"
const FLAVOR := {
	"merit": "O aroma resiste à cheia. Merit acredita que o jarro permaneceu entre as raízes do antigo jardim.",
	"nakht": "Uma espiral no cabo guarda a lembrança de um aprendiz. Nakht quer ouvir aquele bronze cantar outra vez.",
	"adiam": "Cada nó é uma margem. Adiam precisa de caminhos que alguém realmente tenha percorrido.",
	"tarek": "Os nomes de um turno inteiro repousam no Arquivo. Tarek não quer ser o único a lembrá-los.",
	"fisher": "Hori espera no cais. As mãos do irmão conservam um nó que a memória já não sabe nomear."
}

var _ui_scale := 1.0
var embedded := false
var hud: Control
var entries: Array[Dictionary] = []
var selected_id := ""
var list_scroll: ScrollContainer
var detail_scroll: ScrollContainer
var rows: Dictionary = {}
var _details: Control
var _background: Texture2D
var _serif: Font
var _plain: Font
var _selected_button: Button

func configure(owner_hud: Control) -> void:
	hud = owner_hud
	var factor: Variant = hud.get("_factor")
	_ui_scale = float(factor) if factor != null else 1.0
	scale = Vector2.ONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name = "QuestJournalBook"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE if embedded else Control.MOUSE_FILTER_STOP
	size = Vector2(960, 540) * _ui_scale
	_serif = hud.title_font
	_plain = hud.font
	if ResourceLoader.exists(BOOK_IMAGE): _background = load(BOOK_IMAGE) as Texture2D
	entries = entries_for(hud.game.store.data)
	if hud.game.has_method("port_objective"):
		entries[0]["objective"] = hud.game.port_objective()
	elif hud.game.has_method("objective"):
		entries[0]["objective"] = hud.game.objective()
	selected_id = str(hud.get("_selected_quest"))
	if not entries.any(func(entry): return entry["id"] == selected_id):
		selected_id = "" if entries.is_empty() else str(entries[0]["id"])
	hud.set("_selected_quest", selected_id)
	if embedded: _build_v2()
	else: _build()
	_focus_selected.call_deferred()
	queue_redraw()

static func entries_for(data: Dictionary) -> Array[Dictionary]:
	var flags: Dictionary = data.get("flags", {})
	var finished := bool(flags.get("complete", false))
	var echo_open := bool(flags.get("echo", false))
	var main_steps: Array = [
		["Recupere a lembrança da Voz nos Sinos", bool(flags.get("seal_bells", false))],
		["Recupere a lembrança da Maré na Cisterna", bool(flags.get("seal_water", false))],
		["Recupere a lembrança do Céu no Observatório", bool(flags.get("seal_stars", false))],
		["Enfrente o Porteiro Sem Nome", bool(flags.get("boss", false))],
		["Atravesse o limiar das Catacumbas", finished]
	]
	if finished: main_steps.append(["Erga a grade pela Galeria do Eco", echo_open])
	var result: Array[Dictionary] = [{
		"id": "main_port", "category": "main", "name": "A Porta das Três Lembranças",
		"giver": "Travessia pelo Porto", "done": finished and echo_open,
		"objective": "Recupere as três lembranças para abrir a passagem às Catacumbas.",
		"flavor": "Em busca de Iri, Senu segue os vestígios que o Porto ainda conserva.",
		"steps": main_steps, "reward": "Passagem às Catacumbas"
	}]
	# Fase 6: a descida é outra missão (docs/CATACUMBAS.md).
	if finished: result.append(CatacombsPlan.quest(data.get("collected", []), data.get("defeated", [])))
	for raw in Quests.entries(data):
		var entry: Dictionary = raw.duplicate(true)
		entry["id"] = "fisher"
		for id in Quests.QUESTS:
			if entry["name"] == Quests.QUESTS[id]["name"]: entry["id"] = id
		entry["category"] = "side"
		entry["flavor"] = FLAVOR.get(entry["id"], "")
		entry["steps"] = _steps(data, entry["id"])
		result.append(entry)
	return result

static func _steps(data: Dictionary, id: String) -> Array:
	var c: Array = data["collected"]
	var visited: Array = data.get("visited", [])
	var done := "quest_done_" + id in c
	match id:
		"merit": return [["Vá ao Jardim Inundado", done or "garden" in visited or "quest_mirra" in c], ["Encontre o jarro de mirra", done or "quest_mirra" in c], ["Leve-o a Merit", done]]
		"nakht": return [["Vá aos Fornos do Bronze", done or "kilns" in visited or "quest_tenaz" in c], ["Recupere a tenaz marcada", done or "quest_tenaz" in c], ["Devolva a ferramenta a Nakht", done]]
		"tarek": return [["Explore o Arquivo dos Nomes Velados", done or "archive" in visited or "quest_escala" in c], ["Encontre a escala da guarda", done or "quest_escala" in c], ["Leve os nomes a Tarek", done]]
		"adiam": return [["Explore o Aqueduto Silencioso", done or "aqueduct" in visited], ["Explore o Terraço do Farol Partido", done or "beacon" in visited], ["Relate os caminhos a Adiam", done]]
		"fisher":
			var reunion := "fisher_done" in c
			var named := reunion or "fisher_named" in c
			return [["Encontre Sabu no Embarcadouro Velho", named or "fisher_brother_found" in c], ["Receba de Hori o cordão com o nó", named or "fisher_knot" in c], ["Mostre o nó a Sabu", named or "fisher_knot_shown" in c], ["Faça soar o sino da travessia", named or "fisher_bell_rung" in c], ["Ajude Sabu a recordar o nome de Hori", named], ["Retorne a Hori para reunir os irmãos", reunion]]
	return []

func _build() -> void:
	_label(self, "Missões", Rect2(155, 82, 290, 34), 25, INK)
	_label(self, "MEMÓRIAS DA TRAVESSIA", Rect2(156, 119, 288, 20), 11, FADED)
	if not embedded:
		_build_tabs()
		var back := _button(self, "Esc  ·  Voltar", Rect2(779, 502, 122, 29), func(): hud._back())
		back.name = "JournalBack"
		back.add_theme_font_size_override("font_size", roundi(14 * _ui_scale))
		back.add_theme_color_override("font_color", Color("d4bd8f"))
		for style in ["normal", "hover", "pressed", "focus"]: back.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	list_scroll = ScrollContainer.new()
	list_scroll.name = "QuestListScroll"
	list_scroll.position = Vector2(155, 150) * _ui_scale
	list_scroll.size = Vector2(292, 294) * _ui_scale
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Reveal the complete row, including its child labels, on keyboard focus.
	list_scroll.follow_focus = false
	_theme_scroll(list_scroll)
	add_child(list_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", roundi(5 * _ui_scale))
	list_scroll.add_child(list)
	for category in ["main", "side"]:
		var heading := _flow_label(list, "PRINCIPAIS" if category == "main" else "SECUNDÁRIAS", 12, FADED)
		heading.name = "MainQuestsHeading" if category == "main" else "SideQuestsHeading"
		heading.custom_minimum_size.y = 27 * _ui_scale
		var found := false
		for entry in entries:
			if entry["category"] != category: continue
			found = true
			_build_row(list, entry)
		if not found:
			_flow_label(list, "Converse com os moradores para registrar seus pedidos.", 16, FADED).name = "NoSideQuests"
	for index in range(entries.size()):
		var row: Button = rows[entries[index]["id"]]
		row.focus_neighbor_top = row.get_path_to(rows[entries[wrapi(index - 1, 0, entries.size())]["id"]])
		row.focus_neighbor_bottom = row.get_path_to(rows[entries[wrapi(index + 1, 0, entries.size())]["id"]])
	_details = Control.new()
	_details.name = "SelectedQuest"
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_details)
	select_quest(selected_id)

func _build_row(list: VBoxContainer, entry: Dictionary) -> void:
	var id: String = entry["id"]
	var row := Button.new()
	row.name = "Quest_" + id
	row.custom_minimum_size = Vector2(0, 60) * _ui_scale
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.tooltip_text = str(entry["name"])
	row.pressed.connect(func(): select_quest(id))
	row.focus_entered.connect(func(): select_quest(id))
	list.add_child(row)
	var content := MarginContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]: content.add_theme_constant_override("margin_" + side, roundi(10 * _ui_scale))
	for side in ["top", "bottom"]: content.add_theme_constant_override("margin_" + side, roundi(8 * _ui_scale))
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", roundi(4 * _ui_scale))
	content.add_child(lines)
	var title := _flow_label(lines, ("✓  " if entry["done"] else "◆  ") + str(entry["name"]), 17, FADED if entry["done"] else INK)
	# The button owns the row height; its child container cannot enlarge it.
	# Keep long list titles on one line; the details and tooltip retain the name.
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size.x = 254 * _ui_scale
	_flow_label(lines, "Concluída" if entry["done"] else entry["giver"], 12, FADED)
	rows[id] = row

func _build_tabs() -> void:
	var tabs := [["journal", "Missões", "hud_journal.svg"], ["map", "Mapa", "hud_map.svg"], ["inventory", "Inventário", "hud_inventory.svg"], ["tree", "Emanações", "hud_tree.svg"]]
	for index in range(tabs.size()):
		var tab: Array = tabs[index]
		var target: String = tab[0]
		var button := _button(self, "", Rect2(35, 105 + index * 68, 49, 61), func(): hud.show_overlay(target))
		button.name = "JournalTab_" + target
		button.tooltip_text = tab[1]
		var style := StyleBoxFlat.new()
		style.bg_color = Color("8e7046") if index == 0 else Color("152226")
		style.border_color = Color("a58a59")
		style.set_border_width_all(1)
		style.corner_radius_top_left = 3
		style.corner_radius_bottom_left = 3
		button.add_theme_stylebox_override("normal", style)
		var hover := style.duplicate() as StyleBoxFlat
		hover.bg_color = Color("9c8054")
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("focus", hover)
		button.add_theme_stylebox_override("pressed", hover)
		var path := "res://assets/ui/" + str(tab[2])
		if ResourceLoader.exists(path):
			button.icon = load(path) as Texture2D
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_theme_constant_override("icon_max_width", roundi(27 * _ui_scale))
		else:
			button.text = ["≡", "◇", "○", "✧"][index]

func select_quest(id: String) -> void:
	if not rows.has(id): return
	selected_id = id
	hud.set("_selected_quest", id)
	if embedded:
		_selected_button = rows[id]
		_keep_selected_visible()
		if detail_scroll != null: detail_scroll.refresh(true)
		queue_redraw()
		return
	for key in rows:
		var row: Button = rows[key]
		var style := StyleBoxFlat.new()
		style.bg_color = Color(.52, .39, .20, .17) if key == id else Color(0, 0, 0, 0)
		# Fita de lacre na margem marca a missão aberta, como no resto do caderno.
		style.border_color = Color("6f3322") if key == id else Color(.37, .30, .20, .14)
		style.border_width_left = 3 if key == id else 0
		style.border_width_bottom = 1
		row.add_theme_stylebox_override("normal", style)
		var hover := style.duplicate() as StyleBoxFlat
		hover.bg_color = Color(.52, .39, .20, .12)
		row.add_theme_stylebox_override("hover", hover)
		row.add_theme_stylebox_override("pressed", style)
		row.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_selected_button = rows[id]
	_keep_selected_visible()
	if _details == null: return
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	var entry: Dictionary
	for record in entries:
		if record["id"] == id: entry = record; break
	detail_scroll = ScrollContainer.new()
	detail_scroll.name = "QuestDetailsScroll"
	detail_scroll.position = Vector2(523, 83) * _ui_scale
	detail_scroll.size = Vector2(309, 360) * _ui_scale
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_theme_scroll(detail_scroll)
	_details.add_child(detail_scroll)
	var body := VBoxContainer.new()
	body.name = "QuestBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", roundi(9 * _ui_scale))
	detail_scroll.add_child(body)
	_flow_label(body, entry["name"], 23, INK).name = "QuestTitle"
	_flow_label(body, str(entry["giver"]).to_upper(), 12, FADED).name = "QuestGiver"
	_flow_label(body, "PRÓXIMO PASSO", 12, FADED)
	_flow_label(body, str(entry["objective"]), 18, INK).name = "CurrentObjective"
	var flavor := _flow_label(body, str(entry["flavor"]), 16, FADED)
	flavor.add_theme_font_override("font", hud.font)
	_flow_label(body, "OBJETIVOS", 12, FADED)
	for step in entry["steps"]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", roundi(9 * _ui_scale))
		body.add_child(line)
		var mark := _flow_label(line, "✓" if step[1] else "◇", 16, FADED)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mark.custom_minimum_size.x = 20 * _ui_scale
		var item := _flow_label(line, step[0], 18, FADED if step[1] else INK)
		item.name = "ObjectiveStep"
	var reward_status := "CAMINHO" if entry["category"] == "main" else ("RECOMPENSA RECEBIDA" if entry["done"] else "RECOMPENSA")
	_flow_label(body, reward_status, 12, FADED)
	_flow_label(body, entry["reward"], 16, INK).name = "QuestReward"
	queue_redraw()

func _focus_selected() -> void:
	# Font wrapping and container minima settle after the page enters the tree.
	# Bound one-shot callbacks disappear with a closed page; no coroutine can
	# resume against a notebook already removed during rapid tab changes.
	if is_inside_tree():
		get_tree().process_frame.connect(_focus_after_layout, CONNECT_ONE_SHOT)

func _focus_after_layout() -> void:
	if is_inside_tree():
		get_tree().process_frame.connect(_apply_selected_focus, CONNECT_ONE_SHOT)

func _apply_selected_focus() -> void:
	if is_instance_valid(_selected_button) and _selected_button.is_inside_tree():
		_selected_button.grab_focus()
		_keep_selected_visible()

func _keep_selected_visible() -> void:
	if not is_instance_valid(_selected_button) or not is_instance_valid(list_scroll): return
	var top := _selected_button.position.y
	var bottom := top + _selected_button.size.y
	if top < list_scroll.scroll_vertical:
		list_scroll.scroll_vertical = floori(top)
	elif bottom > list_scroll.scroll_vertical + list_scroll.size.y:
		list_scroll.scroll_vertical = ceili(bottom - list_scroll.size.y)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or entries.is_empty(): return
	if event.keycode not in [KEY_UP, KEY_DOWN]: return
	var index := 0
	for i in range(entries.size()):
		if entries[i]["id"] == selected_id: index = i; break
	index = wrapi(index + (-1 if event.keycode == KEY_UP else 1), 0, entries.size())
	select_quest(entries[index]["id"])
	_focus_selected()
	get_viewport().set_input_as_handled()

func _flow_label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.add_theme_font_override("font", _serif)
	result.add_theme_font_size_override("font_size", roundi(font_size * _ui_scale))
	result.add_theme_color_override("font_color", color)
	result.add_theme_constant_override("line_spacing", roundi(3 * _ui_scale))
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result

func _label(parent: Node, text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	# Absolute labels need their width before text enters the tree; otherwise
	# autowrap first measures a zero-width column and leaves a tall minimum size.
	var result := Label.new()
	result.position = rect.position * _ui_scale
	result.size = rect.size * _ui_scale
	result.add_theme_font_override("font", _serif)
	result.add_theme_font_size_override("font_size", roundi(font_size * _ui_scale))
	result.add_theme_color_override("font_color", color)
	result.add_theme_constant_override("line_spacing", roundi(3 * _ui_scale))
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result

func _button(parent: Node, text: String, rect: Rect2, callback: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.position = rect.position * _ui_scale
	result.size = rect.size * _ui_scale
	result.add_theme_font_override("font", _serif)
	result.add_theme_color_override("font_color", Color("d4bd8f"))
	result.pressed.connect(callback)
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(result)
	return result

func _theme_scroll(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 6 * _ui_scale
	var track := StyleBoxFlat.new()
	track.bg_color = Color(.36, .27, .14, .06)
	bar.add_theme_stylebox_override("scroll", track)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(.36, .27, .14, .32)
	grabber.set_corner_radius_all(2)
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]: bar.add_theme_stylebox_override(key, grabber)

func _draw() -> void:
	if embedded:
		_draw_v2()
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _ui_scale)
	draw_rect(Rect2(Vector2.ZERO, Vector2(960, 540)), Color(.025, .05, .06, .98))
	for origin in [Vector2(18, 17), Vector2(942, 17), Vector2(942, 522), Vector2(18, 522)]:
		var direction := Vector2(1 if origin.x < 480 else -1, 1 if origin.y < 270 else -1)
		draw_line(origin, origin + Vector2(100 * direction.x, 0), Color(.70, .57, .36, .35), 1)
		draw_line(origin, origin + Vector2(0, 30 * direction.y), Color(.70, .57, .36, .35), 1)
		_diamond(origin, 3, GOLD)
	if _background != null:
		draw_texture_rect(_background, BOOK_RECT, false)
	else:
		# Usable before the optional painted asset is imported.
		draw_style_box(_book_style(Color("2c2921"), Color("715432"), 8), BOOK_RECT.grow(6))
		draw_style_box(_book_style(PAPER, Color("aa9063"), 5), BOOK_RECT)
		for i in range(5):
			draw_line(Vector2(81 + i * 2, 51), Vector2(81 + i * 2, 481), Color(.28, .18, .08, .09))
			draw_line(Vector2(879 - i * 2, 51), Vector2(879 - i * 2, 481), Color(.28, .18, .08, .09))
		for i in range(12):
			var alpha := .13 * (1.0 - float(i) / 12.0)
			draw_line(Vector2(479 - i, 49), Vector2(479 - i, 484), Color(.22, .14, .07, alpha))
			draw_line(Vector2(480 + i, 49), Vector2(480 + i, 484), Color(.22, .14, .07, alpha))
	_draw_page_marks()
	_diamond(Vector2(480, 15), 6, GOLD)
	_diamond(Vector2(480, 521), 4, GOLD)

func _draw_page_marks() -> void:
	for line in [[Vector2(155, 144), Vector2(447, 144)]]:
		draw_line(line[0], line[1], Color(.32, .24, .13, .35), 1)
func _quest_sketch(at: Vector2) -> void:
	var color := Color(.25, .18, .09, .32)
	if selected_id == "merit":
		var outline := PackedVector2Array([Vector2(-6, -23), Vector2(-5, -17), Vector2(-10, -11), Vector2(-13, -2), Vector2(-10, 10), Vector2(-6, 14), Vector2(6, 14), Vector2(10, 10), Vector2(13, -2), Vector2(10, -11), Vector2(5, -17), Vector2(6, -23)])
		for i in range(outline.size()): outline[i] += at
		draw_polyline(outline, color, 1, true)
		draw_arc(at + Vector2(0, -23), 6, 0, TAU, 12, color, 1)
		draw_arc(at + Vector2(-13, -8), 5, 0, TAU, 10, color, 1)
		draw_arc(at + Vector2(13, -8), 5, 0, TAU, 10, color, 1)
		draw_line(at + Vector2(-11, -2), at + Vector2(11, -2), color, 1)
		_diamond(at + Vector2(0, 5), 4, color)
	elif selected_id == "nakht":
		draw_line(at + Vector2(-12, 13), at + Vector2(6, -15), color, 3)
		var head := PackedVector2Array([at + Vector2(-2, -22), at + Vector2(16, -11), at + Vector2(11, -3), at + Vector2(-7, -14), at + Vector2(-2, -22)])
		draw_polyline(head, color, 1, true)
	elif selected_id == "fisher":
		for i in range(3): draw_arc(at + Vector2(-8 + i * 8, -4), 9, 0, TAU, 16, color, 1)
		draw_line(at + Vector2(-19, 0), at + Vector2(-25, 13), color, 1)
		draw_line(at + Vector2(18, -5), at + Vector2(25, -19), color, 1)
	else:
		var outline := PackedVector2Array([at + Vector2(-18, -20), at + Vector2(-5, -16), at + Vector2(6, -22), at + Vector2(18, -18), at + Vector2(16, 12), at + Vector2(5, 8), at + Vector2(-6, 14), at + Vector2(-19, 10), at + Vector2(-18, -20)])
		draw_polyline(outline, color, 1, true)
		draw_line(at + Vector2(-5, -16), at + Vector2(-6, 14), color, 1)
		draw_line(at + Vector2(6, -22), at + Vector2(5, 8), color, 1)
		_diamond(at + Vector2(6, -7), 5, color)

func _diamond(at: Vector2, radius: float, color: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0), at + Vector2(0, -radius)]), color, 1)

func _book_style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style

# ---------------------------------------------------------------- caderno v2 (16/12/2026)
# Dentro do caderno de pausa a página é desenhada no design de 1920 × 1080 (notebook_ink.gd): lista à
# esquerda por grupo (principal, secundárias, concluídas) e o registro da missão aberta à direita.
# As linhas continuam sendo botões (clique, foco, teclado); o texto é desenhado por cima delas.

const LIST_TOP := 204.0
const LIST_BOTTOM := 860.0
const ROW_HEIGHT := 76.0
const PAGE_TOP := 84.0
const LEFT_X := 316.0
const RIGHT_X := 1016.0
const COLUMN := 572.0
const OCHRE := Color("8a6a3e")
const OLIVE := Color("5f6a44")

func _groups() -> Array:
	var main := entries.filter(func(e): return e["category"] == "main")
	var side := entries.filter(func(e): return e["category"] == "side" and not e["done"])
	var done := entries.filter(func(e): return e["category"] == "side" and e["done"])
	var result := [["Principal", main, "MainQuestsHeading"], ["Secundárias · %d" % side.size(), side, "SideQuestsHeading"]]
	if not done.is_empty(): result.append(["Concluídas · %d" % done.size(), done, "DoneQuestsHeading"])
	return result

func _build_v2() -> void:
	list_scroll = ScrollContainer.new()
	list_scroll.name = "QuestListScroll"
	list_scroll.position = Vector2(LEFT_X, LIST_TOP) * .5 * _ui_scale
	list_scroll.size = Vector2(COLUMN, LIST_BOTTOM - LIST_TOP) * .5 * _ui_scale
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	list_scroll.follow_focus = false
	list_scroll.get_v_scroll_bar().value_changed.connect(func(_v): queue_redraw())
	add_child(list_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", roundi(2 * _ui_scale))
	list_scroll.add_child(list)
	list.sort_children.connect(queue_redraw)
	var ordered: Array[Dictionary] = []
	for group in _groups():
		var heading := Control.new()
		heading.name = group[2]
		heading.custom_minimum_size = Vector2(0, 48) * .5 * _ui_scale
		heading.set_meta("journal_heading", group[0])
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_child(heading)
		if group[1].is_empty():
			var empty := Control.new()
			empty.name = "NoSideQuests"
			empty.custom_minimum_size = Vector2(0, 84) * .5 * _ui_scale
			empty.set_meta("journal_note", "Converse com os moradores para registrar seus pedidos.")
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			list.add_child(empty)
		for entry in group[1]:
			ordered.append(entry)
			var id: String = entry["id"]
			var row := Button.new()
			row.name = "Quest_" + id
			row.custom_minimum_size = Vector2(0, ROW_HEIGHT) * .5 * _ui_scale
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			row.tooltip_text = str(entry["name"])
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			row.pressed.connect(func(): select_quest(id))
			row.focus_entered.connect(func(): select_quest(id))
			row.mouse_entered.connect(queue_redraw)
			row.mouse_exited.connect(queue_redraw)
			list.add_child(row)
			rows[id] = row
	# Raiz vazia, como na versão avulsa: a página não intercepta cliques das fitas.
	_details = Control.new()
	_details.name = "SelectedQuest"
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_details)
	detail_scroll = PaperScroll.new()
	detail_scroll.setup("QuestDetailsScroll", Rect2(RIGHT_X, PAGE_TOP, COLUMN, LIST_BOTTOM - PAGE_TOP), _ui_scale, _paint_details)
	add_child(detail_scroll)
	# A ordem do teclado segue a ordem desenhada.
	entries = ordered
	for index in range(entries.size()):
		var row: Button = rows[entries[index]["id"]]
		row.focus_neighbor_top = row.get_path_to(rows[entries[wrapi(index - 1, 0, entries.size())]["id"]])
		row.focus_neighbor_bottom = row.get_path_to(rows[entries[wrapi(index + 1, 0, entries.size())]["id"]])
	select_quest(selected_id)

## Retângulo de um controle da lista em D (posição atual, já com a rolagem).
func _design_rect(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	var origin := get_global_rect().position
	return Rect2((rect.position - origin) / (.5 * _ui_scale), rect.size / (.5 * _ui_scale))

static func _progress(entry: Dictionary) -> Vector2i:
	var steps: Array = entry.get("steps", [])
	var done := 0
	for step in steps:
		if step[1]: done += 1
	return Vector2i(done, steps.size())

func _draw_v2() -> void:
	Ink.begin(self, _ui_scale)
	var right := LEFT_X + COLUMN
	Ink.page_title(self, _ui_scale, "MISSÕES", "Memórias da travessia", Vector2(LEFT_X, 80), right)
	if list_scroll == null: return
	var view := Rect2(LEFT_X, LIST_TOP, COLUMN, LIST_BOTTOM - LIST_TOP)
	for child in list_scroll.get_child(0).get_children():
		var rect := _design_rect(child)
		if rect.position.y < view.position.y - 1 or rect.end.y > view.end.y + 1: continue
		if child.has_meta("journal_heading"):
			Ink.heading(self, _ui_scale, str(child.get_meta("journal_heading")), Vector2(LEFT_X, rect.position.y + 8), right, Ink.INK)
		elif child.has_meta("journal_note"):
			Ink.paragraph(self, _ui_scale, str(child.get_meta("journal_note")), Vector2(LEFT_X, rect.position.y + 2), COLUMN)
		elif child is Button:
			_draw_row(child, rect)
	Ink.scroll_mark(self, view, list_scroll)
	if detail_scroll != null: Ink.scroll_mark(self, detail_scroll.get_meta("design_rect"), detail_scroll)

func _draw_row(row: Button, rect: Rect2) -> void:
	var id := str(row.name).trim_prefix("Quest_")
	var entry: Dictionary = {}
	for record in entries:
		if record["id"] == id: entry = record
	if entry.is_empty(): return
	var chosen := id == selected_id
	var done := bool(entry["done"])
	if chosen: Ink.frame(self, rect, OCHRE, Color(.54, .42, .24, .20))
	elif row.is_hovered() or row.has_focus(): Ink.frame(self, rect, Ink.RULE, Color(.47, .33, .16, .08))
	var mark := Vector2(rect.position.x + 22, rect.get_center().y)
	if chosen: Ink.diamond(self, mark, 9, OCHRE)
	elif done: Ink.diamond(self, mark, 9, OLIVE)
	else:
		Ink.diamond(self, mark, 9, Ink.FRAME)
		Ink.diamond(self, mark, 6, Color("dccaa3"))
	var progress := _progress(entry)
	var count := "%d / %d" % [progress.x, progress.y]
	var count_w := Ink.width(self, _ui_scale, count, Ink.BODY)
	var color := Ink.NOTE if done else Ink.INK
	var room := rect.size.x - 46 - count_w - 28
	var title := Ink.fitting(self, _ui_scale, [entry["name"]], room)
	var w := Ink.text(self, _ui_scale, title, Vector2(rect.position.x + 46, rect.position.y + 4), Ink.BODY, color)
	if done: draw_rect(Rect2(rect.position.x + 46, rect.position.y + 21, w, 3), Ink.NOTE)
	Ink.text(self, _ui_scale, Ink.fitting(self, _ui_scale, ["Concluída" if done else entry["giver"]], room), Vector2(rect.position.x + 46, rect.position.y + 38), Ink.BODY, Ink.NOTE)
	Ink.text(self, _ui_scale, count, Vector2(rect.end.x - 14 - count_w, rect.position.y + 22), Ink.BODY, color)

## A missão escolhida, na coluna que rola (origem em RIGHT_X, PAGE_TOP).
func _paint_details(page: Control) -> float:
	var entry: Dictionary = {}
	for record in entries:
		if record["id"] == selected_id: entry = record
	if entry.is_empty(): return 0.0
	var main: bool = entry["category"] == "main"
	var kind := "Principal" if main else "Secundária"
	Ink.heading(page, _ui_scale, Ink.fitting(page, _ui_scale, [("%s · %s" % [kind, entry["giver"]]).to_upper(), kind.to_upper()], COLUMN), Vector2.ZERO, COLUMN)
	var y := 38.0
	for line in Ink.wrap_lines(page, _ui_scale, str(entry["name"]), COLUMN, Ink.TITLE, true):
		Ink.text(page, _ui_scale, line, Vector2(0, y), Ink.TITLE, Ink.INK, true)
		y += 50.0
	if str(entry["flavor"]) != "":
		y += 4.0
		y += Ink.paragraph(page, _ui_scale, str(entry["flavor"]), Vector2(0, y), COLUMN, Ink.BODY, Ink.NOTE, 36)
	y += 10.0
	var objective := Ink.wrap_lines(page, _ui_scale, str(entry["objective"]), COLUMN - 32, Ink.BODY)
	var box := Rect2(0, y, COLUMN, 54 + objective.size() * 36)
	Ink.frame(page, box, OCHRE, Color(.54, .42, .24, .10))
	Ink.text(page, _ui_scale, "PRÓXIMO PASSO", box.position + Vector2(16, 8), Ink.BODY, OCHRE, true)
	Ink.paragraph(page, _ui_scale, str(entry["objective"]), box.position + Vector2(16, 44), COLUMN - 32, Ink.BODY, Ink.INK, 36)
	y = box.end.y + 10.0
	var progress := _progress(entry)
	# As três lembranças da travessia principal ficam na ponta do cabeçalho; os nomes, nos passos.
	var heading_right := COLUMN
	if entry["id"] == "main_port" and hud != null and hud.game != null:
		var flags: Dictionary = hud.game.store.data.get("flags", {})
		var seals := [["selo_voz", "seal_bells"], ["selo_mare", "seal_water"], ["selo_ceu", "seal_stars"]]
		heading_right -= 3 * 40.0 + 8.0
		for index in range(3):
			var got := bool(flags.get(seals[index][1], false))
			Ink.icon(page, _ui_scale, Inventory.icon_texture(seals[index][0]), Vector2(COLUMN - 100 + index * 40, y + 16), 32, Color.WHITE if got else Color(.45, .4, .35, .35))
	Ink.heading(page, _ui_scale, "Passos · %d de %d" % [progress.x, progress.y], Vector2(0, y), heading_right, Ink.INK)
	y += 44.0
	var current_marked := false
	for step in entry["steps"]:
		var check := Rect2(0, y + 4, 24, 24)
		var label := str(step[0])
		var color := Ink.INK
		if step[1]:
			color = Ink.NOTE
			page.draw_rect(check, OLIVE)
			page.draw_line(check.position + Vector2(5, 12), check.position + Vector2(10, 18), Ink.SEAL_LIGHT, 3)
			page.draw_line(check.position + Vector2(10, 18), check.position + Vector2(19, 6), Ink.SEAL_LIGHT, 3)
		elif not current_marked:
			current_marked = true
			Ink.frame(page, check, OCHRE, Color(.54, .42, .24, .25), 3)
			Ink.diamond(page, check.get_center(), 6, Ink.SEAL)
			var now := Ink.width(page, _ui_scale, "agora", Ink.BODY)
			if Ink.width(page, _ui_scale, label, Ink.BODY) + now + 20 <= COLUMN - 36: Ink.text(page, _ui_scale, "agora", Vector2(COLUMN - now, y), Ink.BODY, Ink.SEAL)
		else:
			Ink.frame(page, check, Ink.LEAD, Color(0, 0, 0, 0))
		y += Ink.paragraph(page, _ui_scale, label, Vector2(36, y), COLUMN - 36, Ink.BODY, color, 36) + 6.0
	y += 6.0
	var reward_label := "Caminho" if main else ("Recompensa recebida" if entry["done"] else "Recompensa")
	y += Ink.ledger(page, _ui_scale, reward_label, str(entry["reward"]), Vector2(0, y), COLUMN)
	set_meta("journal_bottom", PAGE_TOP + y)
	return y
