extends Control
## HUD v6: desenho ornamental e controles nativos, dados e salvamento reais.

const UI_SIZE := Vector2(960, 540)
const INK := Color("09181e")
const GOLD := Color("cfac70")
const IVORY := Color("f1e8d3")
const MUTED := Color("a3b6ad")
const PORTRAIT_IMAGE := "res://assets/ui/senu_portrait_v7.png"
const PORTRAIT_IDLE_IMAGE := "res://assets/ui/senu_menu_idle_v8.png"
const PortQuests = preload("res://scripts/world/port_quests.gd")
const SkillCatalog = preload("res://scripts/progression/skill_catalog.gd")
const JournalBook = preload("res://scripts/ui/quest_journal_book.gd")
const HUD_STYLE_VERSION := 8
const Notebook = preload("res://scripts/ui/pause_notebook.gd")
const SpeechBubble = preload("res://scripts/ui/npc_speech_bubble.gd")
const BOOK_MODES := ["pause", "journal", "inventory", "map", "notes", "skins", "settings", "controls", "exit"]
const FramePacing = preload("res://scripts/core/frame_pacing.gd")
const TitleMenuButton = preload("res://scripts/ui/title_menu_button.gd")
const TitleVeil = preload("res://scripts/ui/title_veil.gd")
const LoadingVeil = preload("res://scripts/ui/loading_veil.gd")
const VEIL_SOUND = preload("res://assets/audio/ui/titulo_abrir.wav")
const Layout = preload("res://scripts/world/port_layout.gd")
const ButtonFeedback = preload("res://scripts/ui/ui_button_feedback.gd")
const NewJourneyPopup = preload("res://scripts/ui/new_journey_popup.gd")
const MapNotice = preload("res://scripts/ui/map_notice.gd")
const CornerNotice = preload("res://scripts/ui/corner_notice.gd")
const InteractionPrompt = preload("res://scripts/ui/interaction_prompt.gd")
const SeaNames = preload("res://scripts/world/sea_names.gd")
const CatacombsPlan = preload("res://scripts/world/catacombs_layout.gd")
const LifeHousePlan = preload("res://scripts/world/life_house_layout.gd")
const ArchivistFight = preload("res://scripts/world/archivist_encounter.gd")
const Sisters = preload("res://scripts/world/sisters_link.gd")
var game: Node2D
var overlay := ""
var message := ""
var message_color := GOLD
var message_time := 0.0
var dialog_title := ""
var dialog_body := ""
var _conversation_active := false
var conversation_npc_id := ""
var font: Font
var title_font: Font
var _factor := 1.0
var _offset := Vector2.ZERO
var _last_size := Vector2.ZERO
var _return_overlay := ""
var _selection_title := "CONTINUAR"
var _selection_description := "Retome a travessia entre as memórias do Porto."
var _portrait_texture: Texture2D
var _portrait_idle_texture: Texture2D
## Pintura animada e letreiro da tela inicial (scripts/ui/title_veil.gd).
var _title: TitleVeil
var _after_veil := Callable()
var _menu_clock := 0.0
var _redraw_tick := 0.0
var _weapon_icons: Dictionary = {}
## Ícones v1 do HUD (15/12/2026): pixel art desenhada em escala inteira, ver docs/ICONES_V1.md.
const ICONS_V1 := "res://assets/ui/icones_v1/"
const HUD_ICONS := ["sol", "sol_xp", "obolo", "nous", "balsamo_cheio", "balsamo_vazio", "selo_mercurio", "moldura_arma", "moldura_selo", "tecla"]
## Ícone da arma por categoria: o v1 primeiro, o desenho anterior se o v1 faltar.
const WEAPON_ICONS := {
	"espada": ["armas/khopesh_discipulo_48", "res://assets/ui/weapon_khopesh.svg"],
	"leve": ["armas/adagas_discipulo_48", "res://assets/ui/weapon_daggers.svg"],
	"pesada": ["armas/chave_lanca_48", "res://assets/ui/gatekeeper_key_spear.png"]
}
var _hud_icons: Dictionary = {}
var _next_asset_check := 0.0
var _selected_quest := ""
var _book_inventory_selected := ""
var _book_inventory_filter := "Todos"
var _book_map_selected := ""
var _book_note_selected := ""
var _book_return_to := ""
## Desligado por padrão: o jogo segue a taxa do monitor (scripts/core/frame_pacing.gd).
var _limit_fps := false
var _buttons: Array[Button] = []
var _map_notice: Control
var _corner_notice: Control
var _interaction_prompt: Control
var _selected_skill := "vontade"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ButtonFeedback.install(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = preload("res://scripts/ui/ui_typography.gd").body()
	title_font = preload("res://scripts/ui/ui_typography.gd").title()
	theme = preload("res://scripts/ui/ui_typography.gd").make_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_title = TitleVeil.new()
	_title.hide()
	_title.opened.connect(_veil_opened)
	add_child(_title)
	# Aviso "Mapa atualizado" no canto direito (scripts/ui/map_notice.gd).
	_map_notice = MapNotice.new()
	add_child(_map_notice)
	_map_notice.setup(self)
	# Avisos de toast() no mesmo canto, sem caixa (scripts/ui/corner_notice.gd).
	_corner_notice = CornerNotice.new()
	add_child(_corner_notice)
	_corner_notice.setup(self)
	# Convite "E · Falar com…" ao lado do que está perto (scripts/ui/interaction_prompt.gd).
	_interaction_prompt = InteractionPrompt.new()
	add_child(_interaction_prompt)
	_interaction_prompt.setup(self)
	for category in WEAPON_ICONS:
		var path: String = ICONS_V1 + WEAPON_ICONS[category][0] + ".png"
		if not ResourceLoader.exists(path): path = WEAPON_ICONS[category][1]
		if ResourceLoader.exists(path): _weapon_icons[category] = load(path) as Texture2D
	for icon in HUD_ICONS:
		var icon_path: String = ICONS_V1 + "hud/" + icon + ".png"
		if ResourceLoader.exists(icon_path): _hud_icons[icon] = load(icon_path) as Texture2D
	_read_preferences()
	_geometry()

func _process(delta: float) -> void:
	_menu_clock += delta
	message_time = maxf(0, message_time - delta)
	_loot_time = maxf(0, _loot_time - delta)
	if size != _last_size:
		_geometry()
		if overlay != "" and not _title.opening: _build_controls()
	_next_asset_check -= delta
	if _next_asset_check <= 0:
		_next_asset_check = 2
		if _portrait_texture == null and ResourceLoader.exists(PORTRAIT_IMAGE):
			_portrait_texture = load(PORTRAIT_IMAGE) as Texture2D
		if _portrait_idle_texture == null and ResourceLoader.exists(PORTRAIT_IDLE_IMAGE):
			_portrait_idle_texture = load(PORTRAIT_IDLE_IMAGE) as Texture2D
	_tick_hud(delta)
	_redraw_tick += delta
	if _redraw_tick >= 1.0 / 30.0:
		_redraw_tick = 0.0
		queue_redraw()

func _geometry() -> void:
	_last_size = size
	var viewport_size := size if size.x > 0 and size.y > 0 else get_viewport_rect().size
	_factor = minf(viewport_size.x / UI_SIZE.x, viewport_size.y / UI_SIZE.y)
	_offset = (viewport_size - UI_SIZE * _factor) * .5
	if is_instance_valid(_title):
		_title.position = _offset
		_title.size = UI_SIZE * _factor

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo: return
	if event.is_action_pressed("pause_game"):
		if overlay == "": show_overlay("pause")
		else: _back()
		get_viewport().set_input_as_handled()
	elif overlay in ["", "chart"] + BOOK_MODES and event.is_action_pressed("skill_tree"):
		show_overlay("tree")
		get_viewport().set_input_as_handled()
	elif overlay in ["", "chart"] + BOOK_MODES and event.is_action_pressed("world_map"):
		# M desdobra a carta em tela cheia; apertar de novo a dobra.
		show_overlay("" if overlay == "chart" else "chart")
		get_viewport().set_input_as_handled()
	elif InputMap.has_action("quest_journal") and overlay in ["", "chart"] + BOOK_MODES and event.is_action_pressed("quest_journal"):
		show_overlay("" if overlay == "journal" else "journal")
		get_viewport().set_input_as_handled()

func toast(text: String, color: Color = GOLD, duration: float = 3.8) -> void:
	message = text
	message_color = color
	message_time = duration
	if is_instance_valid(_corner_notice): _corner_notice.announce(text)
	if overlay == "new_journey" and has_node("NewJourneyPopup"):
		get_node("NewJourneyPopup").show_error(text)

func show_dialog(title: String, body: String) -> void:
	_conversation_active = false
	dialog_title = title
	dialog_body = body
	_return_overlay = ""
	show_overlay("dialog")

func show_conversation(title: String, body: String, npc_id: String = "") -> void:
	_conversation_active = true
	conversation_npc_id = npc_id
	set_meta("speech_page", 0)
	dialog_title = title
	dialog_body = body
	_return_overlay = ""
	show_overlay("dialog")

func show_overlay(mode: String) -> void:
	if mode != "dialog": _conversation_active = false
	# A Árvore das Emanações tem tela própria: Esc volta ao totem (se veio dele) ou ao jogo.
	if mode == "tree" and overlay != "tree": _tree_return = "tower" if overlay == "tower" else ""
	if mode in BOOK_MODES and overlay not in BOOK_MODES:
		_book_return_to = "intro" if overlay == "intro" else ("tower" if overlay == "tower" else "")
	if mode in ["tree", "map", "notes", "inventory", "skins", "controls", "settings", "journal"] and overlay in ["pause", "intro", ""]:
		_return_overlay = overlay
	if mode == "new_journey": _return_overlay = "intro"
	if mode == "chart" and overlay != "chart": _chart_return = overlay if overlay in BOOK_MODES else ""
	_page_turn = {}
	if page_turn_enabled and overlay in BOOK_MODES and mode in BOOK_MODES and mode != overlay:
		_page_turn = PageTurn.capture(get_viewport())
		if not _page_turn.is_empty(): _page_turn["forward"] = _tab_order(mode) >= _tab_order(overlay)
	overlay = mode
	set_meta(ButtonFeedback.SCREEN_KEY, mode)
	_title.follow(mode)
	get_tree().paused = mode != ""
	mouse_filter = Control.MOUSE_FILTER_STOP if mode != "" else Control.MOUSE_FILTER_IGNORE
	_geometry()
	_build_controls()
	queue_redraw()
	# Fechar o menu da torre (ou o caderno aberto a partir dela) levanta Senu.
	if mode == "" and game != null and game.has_method("tower_overlay_closed"): game.tower_overlay_closed()

func _back() -> void:
	if overlay == "intro": return
	if overlay == "tower":
		show_overlay("")
		return
	if overlay == "tree":
		show_overlay(_tree_return)
		return
	if overlay == "chart":
		show_overlay(_chart_return)
	elif overlay == "controls":
		show_overlay("settings")
	elif overlay in BOOK_MODES:
		show_overlay(_book_return_to)
	else:
		show_overlay(_return_overlay)

func _build_controls() -> void:
	_buttons.clear()
	for child in get_children():
		if child in [_title, _map_notice, _corner_notice, _interaction_prompt]: continue
		remove_child(child)
		child.queue_free()
	if game == null: return
	if overlay == "chart":
		var chart := PortChart.new()
		add_child(chart)
		chart.configure(self)
		return
	if overlay in BOOK_MODES:
		var notebook := Notebook.new()
		add_child(notebook)
		notebook.configure(self, overlay)
		if not _page_turn.is_empty():
			var turn := PageTurn.new()
			add_child(turn)
			turn.configure(self, _page_turn, _page_turn["forward"])
			_page_turn = {}
		return
	match overlay:
		"intro", "new_journey":
			if overlay == "new_journey":
				var popup := NewJourneyPopup.new()
				add_child(popup)
				popup.confirmed.connect(game.begin_new_journey)
				popup.cancelled.connect(func(): show_overlay("intro"))
				popup.configure(_factor, _offset, _anchored_place())
				return
			_title_options()
		"tree":
			var emanations := EmanationsScreen.new()
			add_child(emanations)
			emanations.configure(self, game)
			return
		"map":
			_map_legend()
			_back_button()
		"inventory":
			_inventory_controls()
			_back_button()
		"controls":
			var commands := [["WASD / setas", "Andar"], ["Shift + movimento", "Correr"], ["Espaço", "Rolar / esquivar"],
				["J / mouse esquerdo", "Ataque leve"], ["F", "Ataque forte"], ["K / mouse direito", "Aparar"],
				["Q", "Poder da arma"], ["Tab", "Trocar arma encontrada"], ["E", "Interagir / recolher"],
				["T", "Árvore das Emanações"], ["M / N", "Mapa / missões"], ["Esc", "Pausa / voltar"], ["R", "Usar bálsamo"], ["C", "Selo de Mercúrio¹"]]
			for index in range(commands.size()):
				var column := index / 7
				var row := index % 7
				_label(commands[index][0], Rect2(100 + column * 404, 154 + row * 42, 196, 30), 16, GOLD)
				_label(commands[index][1], Rect2(290 + column * 404, 154 + row * 42, 196, 30), 16, IVORY)
			_back_button()
		"settings":
			var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			_button("Tela cheia: " + ("ativada" if fullscreen else "desativada"), Rect2(112, 163, 660, 47), _toggle_fullscreen, "settings")
			_button("Limite de 60 quadros: " + ("ativado" if _limit_fps else "desativado"), Rect2(112, 223, 660, 47), func():
				_limit_fps = not _limit_fps
				FramePacing.apply(_limit_fps)
				_write_preferences()
				_build_controls(), "settings")
			_label("As alterações são salvas neste computador.\nOs menus aceitam mouse, setas, Tab e Enter.", Rect2(112, 306, 700, 60), 17, MUTED)
			_back_button()
		"dialog":
			if _conversation_active:
				var speech := SpeechBubble.new()
				add_child(speech)
				speech.finished.connect(func(): show_overlay(""))
				speech.configure(self, dialog_title, dialog_body, conversation_npc_id)
			else:
				var portrait := _find_npc_portrait(dialog_title)
				var text_rect := Rect2(100, 156, 530 if portrait != null else 760, 250)
				_scroll_text(dialog_body, text_rect, 19)
				_back_button()
		"journal":
			var book := JournalBook.new()
			book.name = "QuestJournalBook"
			book.position = _offset
			book.scale = Vector2.ONE * _factor
			book.size = UI_SIZE
			add_child(book)
			book.configure(self)
		"shop":
			ShopPanel.build(self, game)
			_back_button()
		"tower":
			var tower := TowerPanel.new()
			add_child(tower)
			tower.configure(self, game)
			return
	if not _buttons.is_empty():
		for button in _buttons:
			if not button.disabled:
				_focus_button.call_deferred(button)
				break

## Sem jornada guardada não há o que retomar, e a opção nem aparece.
func _title_options() -> void:
	var top := 294.0
	if game.store.loaded_existing:
		var resume := _button("Retomar jornada", Rect2(66, top, 285, 57), func(): open_veil(game.start_journey), "", "", false)
		(resume as TitleMenuButton).note = _anchored_place()
		top += 60
	for option: Array in [["Nova jornada", _ask_new_journey], ["Configurações", func(): show_overlay("settings")], ["Sair", game.save_and_quit]]:
		_button(option[0], Rect2(66, top, 285, 38), option[1])
		top += 41
	# As setas dão a volta na lista.
	_buttons[0].focus_neighbor_top = _buttons[0].get_path_to(_buttons[-1])
	_buttons[-1].focus_neighbor_bottom = _buttons[-1].get_path_to(_buttons[0])

func _ask_new_journey() -> void:
	if game.store.loaded_existing or bool(game.store.data["flags"].get("opening_seen", false)): show_overlay("new_journey")
	else: open_veil(game.start_journey, true)

## Nome do lugar da torre em que a jornada foi guardada.
func _anchored_place() -> String:
	var tower := str(game.store.data["checkpoint"]) + "_spawn"
	if CatacombsPlan.MARKERS.has(tower): return CatacombsPlan.room_name(CatacombsPlan.room_at(CatacombsPlan.marker(tower)))
	if LifeHousePlan.MARKERS.has(tower): return LifeHousePlan.room(LifeHousePlan.room_at(LifeHousePlan.marker(tower)))["name"]
	var marker: Variant = Layout.MARKERS.get({"hub": "hub_spawn"}.get(game.store.data["checkpoint"], game.store.data["checkpoint"]))
	if not marker is Vector2: return ""
	var id := Layout.room_at(Layout.iso(marker))
	for room in Layout.ROOMS:
		if room["id"] == id: return room["name"]
	return ""

## O pano da tela inicial se abre e só então `then` acontece. Qualquer tecla ou clique adianta.
func open_veil(then: Callable, to_black := false) -> void:
	if _title.opening: return
	if not _title.visible or not LoadingVeil.wanted(get_tree()):
		then.call()
		return
	_after_veil = then
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null: focused.release_focus()
	for option in find_children("*", "Button", true, false):
		if option is TitleMenuButton: option.retire()
	for child in get_children():
		if child is TitleMenuButton or child is NewJourneyPopup:
			child.process_mode = Node.PROCESS_MODE_DISABLED
			child.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(child, "modulate:a", 0.0, TitleVeil.UI_FADE)
	ButtonFeedback.play_sound(self, VEIL_SOUND, -6.0)
	_title.open(to_black)

func _veil_opened() -> void:
	var then := _after_veil
	_after_veil = Callable()
	if then.is_valid(): then.call()

func _input(event: InputEvent) -> void:
	if not _title.opening: return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.pressed and not event.is_echo():
		_title.skip()
	if not event is InputEventMouseMotion: get_viewport().set_input_as_handled()

func _focus_button(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and button.get_parent() == self:
		if button is TitleMenuButton: button.focus_silently()
		else: button.grab_focus()

func _back_button() -> void:
	_button("Voltar · Esc", Rect2(373, 445, 214, 35), _back, "back", "", true)

func _button(caption: String, rect: Rect2, callback: Callable, icon: String = "", description: String = "", centered: bool = false) -> Button:
	var button: Button = TitleMenuButton.new() if overlay in ["intro","new_journey"] else Button.new()
	if button is TitleMenuButton:
		button.ui_scale = _factor
		button.line = _buttons.size()
	button.text = caption
	button.position = _offset + rect.position * _factor
	button.size = rect.size * _factor
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font", title_font)
	button.add_theme_font_size_override("font_size", maxi(9, roundi((24 if overlay == "intro" else 20 if overlay == "pause" else 17) * _factor)))
	button.add_theme_color_override("font_color", IVORY)
	button.add_theme_color_override("font_disabled_color", Color("7b8985"))
	button.add_theme_color_override("font_hover_color", Color("ffe6ac"))
	var path := "res://assets/ui/hud_" + icon + ".svg"
	if not icon.is_empty() and ResourceLoader.exists(path):
		button.icon = load(path) as Texture2D
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", maxi(12, roundi(24 * _factor)))
		button.add_theme_constant_override("h_separation", roundi(16 * _factor))
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(.08, .16, .17, .84) if style_name in ["hover", "pressed"] else Color(.035, .075, .09, .65)
		if overlay == "pause" and style_name == "normal": style.bg_color.a = 0
		style.border_color = GOLD if style_name in ["hover", "focus"] else Color(.55, .43, .25, .56)
		style.set_border_width_all(1 if overlay != "pause" or style_name != "normal" else 0)
		style.set_content_margin(SIDE_LEFT, (11 if centered else 17) * _factor)
		style.set_content_margin(SIDE_RIGHT, 10 * _factor)
		button.add_theme_stylebox_override(style_name, style)
	button.pressed.connect(callback)
	if not description.is_empty():
		var title := caption.to_upper()
		button.mouse_entered.connect(func(): _select_description(title, description))
		button.focus_entered.connect(func(): _select_description(title, description))
	add_child(button)
	_buttons.append(button)
	return button

func _label(text: String, rect: Rect2, point_size: int, color: Color = IVORY, serif: bool = false) -> Label:
	var label := Label.new()
	var chosen_font: Font = title_font if serif else font
	var actual_size := maxi(8, roundi(point_size * _factor))
	label.text = _wrapped_text(text, rect.size.x * _factor - 4, chosen_font, actual_size)
	label.position = _offset + rect.position * _factor
	label.size = rect.size * _factor
	label.clip_text = true
	label.add_theme_font_override("font", chosen_font)
	label.add_theme_font_size_override("font_size", actual_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label

func _wrapped_text(text: String, width: float, chosen_font: Font, point_size: int) -> String:
	var lines := PackedStringArray()
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var proposed := word if line.is_empty() else line + " " + word
			if not line.is_empty() and chosen_font.get_string_size(proposed, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x > width:
				lines.append(line)
				line = word
			else:
				line = proposed
		lines.append(line)
	return "\n".join(lines)

func _scroll_text(text: String, rect: Rect2, point_size: int) -> void:
	var scroll := ScrollContainer.new()
	scroll.position = _offset + rect.position * _factor
	scroll.size = rect.size * _factor
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var actual_size := maxi(8, roundi(point_size * _factor))
	var body := Label.new()
	body.text = _wrapped_text(text, (rect.size.x - 22) * _factor, font, actual_size)
	body.add_theme_font_override("font", font)
	body.add_theme_font_size_override("font_size", actual_size)
	body.add_theme_color_override("font_color", IVORY)
	body.custom_minimum_size = Vector2((rect.size.x - 22) * _factor, 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

func _select_description(title: String, description: String) -> void:
	_selection_title = title
	_selection_description = description
	queue_redraw()

func _text(text: String, position: Vector2, point_size: int = 14, color: Color = IVORY, serif: bool = false) -> void:
	# Fonts rasterize at the final interface size, rather than scaling a tiny glyph.
	draw_set_transform(Vector2.ZERO)
	draw_string(title_font if serif else font, (_offset + position * _factor).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, roundi(point_size * _factor)), color)
	draw_set_transform(_offset, 0.0, Vector2.ONE * _factor)

func _fit_text(text: String, position: Vector2, width: float, point_size: int = 20, color: Color = IVORY, serif: bool = false) -> void:
	var chosen_font: Font = title_font if serif else font
	var actual := point_size
	while chosen_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, actual).x > width and actual > 14: actual -= 1
	_text(text, position, actual, color, serif)

func _text_block(text: String, position: Vector2, width: float, point_size: int, line_height: float, color: Color = IVORY, serif: bool = false, max_lines: int = 2) -> void:
	var chosen_font: Font = title_font if serif else font
	var lines := _wrapped_text(text, width, chosen_font, point_size).split("\n")
	for index in range(mini(max_lines, lines.size())):
		var line := lines[index]
		if index == max_lines - 1 and lines.size() > max_lines:
			while chosen_font.get_string_size(line + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x > width and not line.is_empty(): line = line.left(-1)
			line += "…"
		_text(line, position + Vector2(0, index * line_height), point_size, color, serif)

func _diamond(center: Vector2, radius: float, color: Color = GOLD, filled: bool = false) -> void:
	var points := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)])
	if filled: draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		draw_polyline(points, color, 1, true)

func _frame(rect: Rect2, filled: bool = true, opacity: float = .93) -> void:
	if filled: draw_rect(rect, Color(INK.r, INK.g, INK.b, opacity))
	draw_rect(rect, Color(GOLD.r, GOLD.g, GOLD.b, .8), false, 1)
	draw_rect(rect.grow(-7), Color(GOLD.r, GOLD.g, GOLD.b, .23), false, 1)
	for point in [rect.position + Vector2(6, 6), Vector2(rect.end.x - 6, rect.position.y + 6), rect.end - Vector2(6, 6), Vector2(rect.position.x + 6, rect.end.y - 6)]:
		_diamond(point, 3, GOLD)

func _sun(center: Vector2, radius: float, opacity: float = 1.0) -> void:
	var color := Color(GOLD.r, GOLD.g, GOLD.b, opacity)
	draw_arc(center, radius * .36, 0, TAU, 32, color, 1, true)
	for index in range(8):
		var direction := Vector2.RIGHT.rotated(index * TAU / 8)
		draw_line(center + direction * radius * .48, center + direction * radius, color, 1, true)
	_diamond(center, radius * 1.3, color)

func _draw() -> void:
	if game == null or game.player == null or font == null: return
	draw_set_transform(_offset, 0, Vector2.ONE * _factor)
	if overlay in ["intro", "new_journey"]: return   # title_veil.gd desenha a tela inteira
	if overlay in BOOK_MODES or overlay == "chart": return
	# Menu da torre: sem letreiro nem caixa da arma; o painel se desenha sozinho.
	if overlay == "tower" or overlay == "tree": return
	_draw_gameplay()
	if overlay != "" and not _conversation_active: _draw_modal()

const ClockBadge = preload("res://scripts/ui/clock_badge.gd")
## Gameplay chrome stays open to the world: only small corner marks, a
## health ribbon and the current area. Objectives live in the notebook.
func _draw_gameplay() -> void:
	var hero = game.player
	var data: Dictionary = game.store.data
	var health := clampf(float(hero.health) / maxf(1, hero.max_health), 0, 1)
	if health > 0 and health < .25 and overlay == "": _draw_low_health(health)
	# Canto superior: o sol guarda o nível e o anel de XP; ao lado, só a vida.
	_hud_shade(Rect2(28, 32, 222, 48))
	var sun := Vector2(54, 56)
	var progress := Economy.level_progress(Economy.xp(data))
	_sun_badge(sun, clampf(float(progress.x) / maxf(1, progress.y), 0, 1), Economy.level(data))
	var track := Rect2(90, 50, 150, 9)
	_ribbon(track.grow(2), Color(INK, .88))
	_ribbon(track, Color("2c2224"))
	if _health_trail > health + .002:
		_ribbon(Rect2(track.position, Vector2(maxf(7, track.size.x * _health_trail), track.size.y)), Color("e2c79c", .8))
	if health > 0:
		_ribbon(Rect2(track.position, Vector2(maxf(7, track.size.x * health), track.size.y)), Color("a84442"))
		draw_line(track.position + Vector2(4, 1.5), track.position + Vector2(maxf(5, track.size.x * health - 4), 1.5), Color(1, .86, .78, .22), 1)
	# Números e contadores aparecem quando mudam; no caderno ficam sempre visíveis.
	var vitals := 1.0 if health < .35 else clampf(_vitals_time / .5, 0, 1)
	var x := 91.0
	if vitals > 0:
		var numbers := "%d / %d" % [hero.health, hero.max_health]
		_text(numbers, Vector2(x, 78), 12, Color(IVORY, vitals), true)
		x += font.get_string_size(numbers, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16
	var counters := clampf(_counters_time / .5, 0, 1)
	if counters > 0:
		if not _pixel_icon("obolo", Vector2(x + 4, 73.5), 10.5, Color(1, 1, 1, counters)):
			draw_circle(Vector2(x + 3, 74), 3.5, Color(LOOT_COIN, counters))
		_text(str(Economy.coins(data)), Vector2(x + 12, 78), 12, Color(IVORY, counters))
		x += 23 + font.get_string_size(str(Economy.coins(data)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		if not _pixel_icon("nous", Vector2(x + 1, 73), 12, Color(1, 1, 1, counters)):
			_diamond(Vector2(x, 74), 3, Color(GOLD, counters))
		_text("%d Nous" % data["fragments"], Vector2(x + 8, 78), 12, Color(GOLD, counters))
	if _loot_time > 0 and overlay == "": _draw_loot_ticker()
	_draw_balm()
	if _area_time > 0 and overlay == "": _draw_area_banner()
	# Canto inferior: a arma e o Selo como ícones com recarga em varredura.
	var weapon = hero.equipped_weapon()
	var has_seal: bool = "selo_mercurio" in data["skills"]
	_hud_shade(Rect2(30, 470, 92 if has_seal else 46, 46))
	var slot := Rect2(30, 470, 46, 46)
	var total: float = maxf(.01, float(weapon.power_cooldown) * float(hero.power_cooldown_scale))
	_skill_slot(slot, "Q", hero.power_cooldown_remaining, total)
	if _weapon_icons.has(weapon.category):
		var icon_tint := Color.WHITE if hero.power_cooldown_remaining <= 0 else Color(.62, .62, .62)
		var weapon_icon: Texture2D = _stage_weapon_icon(data, weapon)
		if weapon_icon.resource_path.begins_with(ICONS_V1): _pixel_texture(weapon_icon, slot.get_center(), 34, icon_tint)
		else: draw_texture_rect(weapon_icon, slot.grow(-6), false, icon_tint)
	_slot_cooldown(slot, hero.power_cooldown_remaining, total)
	_slot_key(slot, "Q")
	# Fase 4: o glifo gravado na arma, num selo no canto de cima.
	var glyph_icon := _glyph_icon(Inscriptions.inscription(data, str(weapon.id)))
	if glyph_icon != null:
		draw_rect(Rect2(slot.end.x - 15, slot.position.y - 3, 18, 18), Color(.03, .06, .07, .82))
		_pixel_texture(glyph_icon, Vector2(slot.end.x - 6, slot.position.y + 6), 16, Color.WHITE)
	if has_seal:
		var seal_slot := Rect2(84, 482, 34, 34)
		var seal_value: Variant = hero.get("seal_cooldown_remaining")
		var seal_cooldown := float(seal_value) if seal_value != null else 0.0
		var seal_total := 6.0 if "convergencia_nous" in data["skills"] else 8.0
		_skill_slot(seal_slot, "C", seal_cooldown, seal_total)
		if not _pixel_icon("selo_mercurio", seal_slot.get_center(), 24, Color.WHITE if seal_cooldown <= 0 else Color(.55, .55, .55)):
			_mercury(seal_slot.get_center(), Color(GOLD, 1.0 if seal_cooldown <= 0 else .45))
		_slot_cooldown(seal_slot, seal_cooldown, seal_total)
		_slot_key(seal_slot, "C")
	if _weapon_time > 0 and overlay == "":
		var fade := clampf(_weapon_time / .6, 0, 1)
		var name_x := 128.0 if has_seal else 86.0
		_soft_text(Families.display_name(data, weapon), Vector2(name_x, 502), 34, Color(CornerNotice.LIGHT, fade))
	if is_instance_valid(game.boss) and game.boss.health > 0 and overlay == "":
		var active: Variant=game.boss.get("encounter_active")
		if active==true or (active==null and hero.position.distance_to(game.boss.position)<240):
			_draw_boss_bar(float(game.boss.health) / maxf(1, game.boss.max_health), game.boss.get("phase") == 2)
	if overlay == "" and Sisters.active(game):
		# As Irmãs não passam por game.boss: a barra lê a verdadeira.
		var sister := Sisters.boss(game)
		if sister != null and sister.get("struck") != false and float(sister.get("health")) > 0:
			_draw_boss_bar(float(sister.get("health")) / maxf(1, float(sister.get("max_health"))), sister.get("half") == 2, "Irmãs do Eco", _bar_alpha)
	if overlay == "":
		var archivist := ArchivistFight.fighting(game)
		if archivist != null:
			_draw_boss_bar(float(archivist.health) / archivist.max_health, archivist.health <= archivist.HALF, "O Arquivista")

## Nome do chefe e uma barra fina, sem caixa. Na segunda fase a barra fica cor de brasa.
func _draw_boss_bar(health: float, desperate: bool, title := "O Porteiro Sem Nome", alpha := 1.0) -> void:
	_soft_text(title, Vector2(480, 430), 40, Color(CornerNotice.LIGHT, alpha), .5)
	var track := Rect2(240, 440, 480, 6)
	for ring in [4.0, 2.5, 1.0]: _pill(track.grow(ring), Color(CornerNotice.SHADE, .22 * alpha))
	_pill(track, Color(CornerNotice.SHADE, .8 * alpha))
	if health > 0: _pill(Rect2(track.position, Vector2(maxf(track.size.y, track.size.x * clampf(health, 0, 1)), track.size.y)), Color(Color("d0603a") if desperate else CornerNotice.AMOUNT, alpha))

func _pill(rect: Rect2, color: Color) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = color
	shape.set_corner_radius_all(ceili(rect.size.y * .5))
	draw_style_box(shape, rect)

## Texto no estilo dos avisos do canto. `at` é a linha de base nas medidas do HUD (960 × 540);
## `points` é o tamanho em 1080p; `align` 0 começa em `at` e .5 centraliza.
func _soft_text(text: String, at: Vector2, points: float, color: Color, align := 0.0) -> void:
	var to_window := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	var f := maxf(.01, .5 * _factor * to_window.get_scale().x)
	var px := maxi(1, roundi(points * f))
	var wide := CornerNotice.SANS_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_set_transform_matrix(to_window.affine_inverse())
	CornerNotice.ink(self, CornerNotice.SANS_BOLD, (to_window * (_offset + at * _factor) - Vector2(wide * align, 0)).round(), text, px, Color(color, 1), color.a, f)
	draw_set_transform(_offset, 0, Vector2.ONE * _factor)

func _draw_modal() -> void:
	draw_rect(Rect2(Vector2.ZERO, UI_SIZE), Color(.015, .03, .04, .77))
	_frame(Rect2(51, 44, 858, 451), true, .96)
	_sun(Vector2(480, 44), 22, .65)
	_sun(Vector2(480, 495), 22, .65)
	var titles := {"pause": "Uma pausa entre os véus", "tree": "Árvore das Emanações", "map": "Memórias do Porto", "journal": "Caderno de Missões · N", "inventory": "Inventário da travessia", "controls": "Controles", "settings": "Configurações", "dialog": dialog_title, "new_journey": "Uma nova travessia", "shop": dialog_title}
	_fit_text(titles.get(overlay, "O Nono Véu"), Vector2(83, 101), 780, 34, IVORY, true)
	draw_line(Vector2(84, 118), Vector2(414 if overlay == "pause" else 875, 118), GOLD.darkened(.28), 1)
	_diamond(Vector2(249 if overlay == "pause" else 480, 118), 4)
	match overlay:
		"pause":
			draw_line(Vector2(427, 139), Vector2(427, 471), GOLD.darkened(.5), 1)
			_sun(Vector2(665, 260), 115, .12)
			if _portrait_texture != null: _portrait(_portrait_texture, Rect2(451, 134, 424, 267))
			draw_line(Vector2(464, 405), Vector2(867, 405), GOLD.darkened(.55), 1)
			_fit_text(_selection_title, Vector2(466, 432), 380, 20, GOLD)
			_fit_text(_selection_description, Vector2(466, 458), 380, 15, MUTED)
		"map":
			_text("Lugares recordados, caminhos descobertos e selos da travessia.", Vector2(84, 143), 12, MUTED)
			_draw_map()
		"inventory":
			_text("O que foi encontrado permanece na memória.", Vector2(84, 143), 13, MUTED)
			for index in range(2): _frame(Rect2(86 + index * 404, 166, 384, 205), true, .7)
		"controls": _text("O mouse mira o cursor. ¹ Selo de Mercúrio: aprenda na Árvore das Emanações.", Vector2(99, 143), 12, MUTED)
		"shop": ShopPanel.draw(self, game)
		"dialog":
			var portrait := _find_npc_portrait(dialog_title)
			if portrait != null:
				var p_rect := Rect2(650, 140, 220, 260)
				_frame(p_rect, true, .85)
				var canvas := Vector2(160, 192)
				var factor := minf((p_rect.size.x - 20) / canvas.x, (p_rect.size.y - 20) / canvas.y)
				var fitted := canvas * factor
				var dest := Rect2(p_rect.get_center() - fitted * .5, fitted)
				var src := Rect2(Vector2.ZERO, canvas)
				draw_texture_rect_region(portrait, dest, src)
				draw_rect(p_rect, GOLD.darkened(.35), false, 1.0)

func _find_npc_portrait(title: String) -> Texture2D:
	var lower := title.to_lower()
	var path := ""
	if lower == "senu": path = "res://assets/ui/dialogue_v15/senu.png"
	elif "mendigo" in lower or "cordas" in lower or "alaúde" in lower or "alaude" in lower: path = "res://assets/ui/dialogue_v15/mendigo.png"
	elif "escriba" in lower: path = "res://assets/ui/dialogue_v15/escriba.png"
	elif "peixeira" in lower: path = "res://assets/ui/dialogue_v15/peixeira.png"
	elif "tamareiro" in lower or "tâmara" in lower: path = "res://assets/ui/dialogue_v15/tamareiro.png"
	elif "padeira" in lower or "pão" in lower: path = "res://assets/ui/dialogue_v15/padeira.png"
	elif "cervejeiro" in lower or "cerveja" in lower or "caravaneiro" in lower: path = "res://assets/ui/dialogue_v15/cervejeiro.png"
	elif "peregrina" in lower: path = "res://assets/ui/dialogue_v15/peregrina.png"
	elif "pescador" in lower or "sabu" in lower or "hori" in lower: path = "res://assets/ui/dialogue_v15/fisherman.png"
	elif "sacerdote" in lower: path = "res://assets/ui/dialogue_v15/sacerdote.png"
	elif "alquimista" in lower: path = "res://assets/ui/dialogue_v15/alquimista.png"
	elif "sentinela" in lower: path = "res://assets/ui/dialogue_v15/sentinela.png"
	elif "mercadora" in lower: path = "res://assets/ui/dialogue_v15/mercadora.png"
	elif "estivador" in lower: path = "res://assets/ui/dialogue_v15/estivador.png"
	elif "carregador" in lower: path = "res://assets/ui/dialogue_v15/carregador.png"
	elif "marinheiro" in lower: path = "res://assets/ui/dialogue_v15/marinheiro.png"
	elif "velho" in lower: path = "res://assets/ui/dialogue_v15/velho.png"
	elif "aguadeira" in lower: path = "res://assets/ui/dialogue_v15/aguadeira.png"
	elif "remador" in lower: path = "res://assets/ui/dialogue_v15/remador.png"
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _cover(texture: Texture2D, rect: Rect2) -> void:
	var texture_size := texture.get_size()
	var ratio := maxf(rect.size.x / texture_size.x, rect.size.y / texture_size.y)
	var source_size := rect.size / ratio
	draw_texture_rect_region(texture, rect, Rect2((texture_size - source_size) * .5, source_size))

func _contain(texture: Texture2D, rect: Rect2) -> void:
	var factor := minf(rect.size.x / texture.get_width(), rect.size.y / texture.get_height())
	var fitted := texture.get_size() * factor
	draw_texture_rect(texture, Rect2(rect.get_center() - fitted * .5, fitted), false)

func _portrait(texture: Texture2D, rect: Rect2) -> void:
	var canvas := Vector2(160, 192)
	var factor := minf(rect.size.x / canvas.x, rect.size.y / canvas.y)
	var fitted := canvas * factor
	var destination := Rect2(rect.get_center() - fitted * .5, fitted)
	if _portrait_idle_texture == null:
		draw_texture_rect_region(texture, destination, Rect2(Vector2.ZERO, texture.get_size()))
		return
	var cycle := fmod(_menu_clock, 5.2)
	var blink := mini(5, int((cycle - 4.7) / .05)) if cycle >= 4.7 and cycle < 5.0 else 0
	var ribbon := 6 + int(_menu_clock * 5.0) % 6
	for frame in [blink, ribbon]:
		var source := Rect2(Vector2(frame % 4, frame / 4) * canvas, canvas)
		draw_texture_rect_region(_portrait_idle_texture, destination, source)

func _inventory_controls() -> void:
	for index in range(game.player.weapons.size()):
		var weapon = game.player.weapons[index]
		var unlocked: bool = game.player.weapon_unlocked[index]
		var rect := Rect2(105 + index * 404, 181, 344, 40)
		_label(Families.display_name(game.store.data, weapon) if unlocked else "Memória ainda velada", rect, 22, GOLD, true)
		_label(weapon.description if unlocked else "Explore os desvios do Porto para encontrar outra arma.", Rect2(rect.position + Vector2(0, 53), Vector2(335, 75)), 17, MUTED)
		if unlocked:
			var weapon_index: int = index
			var button := _button("Equipada" if game.player.weapon_index == index else "Equipar", Rect2(rect.position + Vector2(0, 133), Vector2(335, 38)), func():
				if game.player.equip_weapon(weapon_index):
					game.store.data["equipped"] = DemoSaveStore.WEAPONS[weapon_index]
					game.call("_save")
				_build_controls(), "diamond", "", true)
			button.disabled = game.player.weapon_index == index
	_label("%d Fragmentos de Nous   ·   %d emanações recordadas   ·   nível %d   ·   %d %s" % [game.store.data["fragments"], game.store.data["skills"].size(), Economy.level(game.store.data), Economy.coins(game.store.data), Economy.CURRENCY], Rect2(104, 397, 740, 30), 17, GOLD)

func _map_legend() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = _offset + Vector2(688, 161) * _factor
	scroll.size = Vector2(190, 267) * _factor
	add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", roundi(9 * _factor))
	scroll.add_child(list)
	var number := 0
	for room in PortLayout.ROOMS:
		if room["id"] not in game.store.data["visited"]: continue
		number += 1
		var label := Label.new()
		label.text = "%02d  %s" % [number, room.get("label", room["name"])]
		label.add_theme_font_size_override("font_size", maxi(14, roundi(14 * _factor)))
		label.add_theme_color_override("font_color", GOLD if room["id"] == game.current_room else MUTED)
		label.custom_minimum_size.x = 171 * _factor
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(label)

func _draw_map() -> void:
	var chart := Rect2(80, 159, 583, 271)
	var revealed: Array[Dictionary] = []
	var hero_position := _map_hero()
	var bounds := Rect2(hero_position - Vector2.ONE, Vector2.ONE * 2)
	# Com o Mapa das rotas de Adiam, os setores ainda não visitados viram contornos.
	var hinted: Array[Dictionary] = []
	var routes := ShopCatalog.reveals_map(game.store.data)
	for room in PortLayout.ROOMS:
		if room["id"] not in game.store.data["visited"]:
			if routes and room["id"] not in ShopCatalog.MAP_HIDDEN:
				hinted.append(room)
				for corner in _map_room_shape(room): bounds = bounds.expand(corner)
			continue
		revealed.append(room)
		for corner in _map_room_shape(room): bounds = bounds.expand(corner)
	draw_rect(chart, Color("0d2027"))
	draw_rect(chart, GOLD.darkened(.67), false, 1)
	if revealed.is_empty():
		_text("Explore para recordar os caminhos.", chart.position + Vector2(100, 140), 18, MUTED, true)
		return
	var scale_factor := minf((chart.size.x - 32) / maxf(bounds.size.x, 1), (chart.size.y - 32) / maxf(bounds.size.y, 1))
	var origin := chart.get_center() - bounds.get_center() * scale_factor
	for room in hinted:
		var sketch := PackedVector2Array()
		for corner in _map_room_shape(room): sketch.append(origin + corner * scale_factor)
		sketch.append(sketch[0])
		draw_polyline(sketch, MUTED.darkened(.45), 1)
	var centers: Dictionary = {}
	for room in revealed:
		var rect: Rect2i = room["rect"]
		centers[room["id"]] = origin + PortLayout.iso(Vector2(rect.position) + (Vector2(rect.size) - Vector2.ONE) / 2) * scale_factor
	for link in PortLayout.ROOM_LINKS:
		var required_flag: String = link[2] if link.size() > 2 else ""
		if required_flag != "" and not game.store.data["flags"].get(required_flag, false): continue
		if centers.has(link[0]) and centers.has(link[1]):
			draw_line(centers[link[0]], centers[link[1]], GOLD.darkened(.48) if required_flag != "" else MUTED.darkened(.55), 2)
	var number := 0
	for room in revealed:
		number += 1
		var outline := PackedVector2Array()
		for corner in _map_room_shape(room): outline.append(origin + corner * scale_factor)
		var current: bool = room["id"] == game.current_room
		draw_colored_polygon(outline, Color("496754") if current else Color("294244"))
		outline.append(outline[0])
		draw_polyline(outline, GOLD if current else MUTED.darkened(.35), 1)
		var center: Vector2 = centers[room["id"]]
		draw_circle(center, 9, Color("0c242a"))
		_text(str(number), center + Vector2(-4 if number < 10 else -7, 4), 11, GOLD if current else IVORY)
	var hero_marker: Vector2 = origin + hero_position * scale_factor
	_diamond(hero_marker, 5, Color("b9efd8"), true)
	_text("◆ Senu · ouro: área atual · role a legenda", Vector2(84, 440), 13, MUTED)

## O contorno de uma sala no mapa: o retângulo, ou o desenho próprio ("outline")
## de salas como a Ilha do Bennu, que segue a costa.
func _map_room_shape(room: Dictionary) -> PackedVector2Array:
	if not room.has("outline"): return _map_room_corners(room["rect"])
	var shape := PackedVector2Array()
	for point in room["outline"]: shape.append(PortLayout.iso(point))
	return shape

func _map_room_corners(rect: Rect2i) -> PackedVector2Array:
	var start := Vector2(rect.position) - Vector2(.5, .5)
	var finish := Vector2(rect.end) - Vector2(.5, .5)
	return PackedVector2Array([PortLayout.iso(start), PortLayout.iso(Vector2(finish.x, start.y)), PortLayout.iso(finish), PortLayout.iso(Vector2(start.x, finish.y))])

const AimPrefs = preload("res://scripts/core/aim_prefs.gd")

func _preferences_path() -> String:
	return "user://qa/ui_preferences.cfg" if game != null and bool(game.get("qa_mode")) else "user://ui_preferences.cfg"

func _read_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(_preferences_path()) == OK:
		# Chave nova: a antiga ("limit_fps") era gravada ligada junto com as outras
		# preferências, sem o jogador escolher, e prendia monitores rápidos em 60.
		_limit_fps = bool(config.get_value("display", "limit_fps_60", false))
	AimPrefs.read(config)
	FramePacing.apply(_limit_fps)
	if DisplayServer.get_name() != "headless":
		if config.has_section_key("display", "fullscreen"):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(config.get_value("display", "fullscreen", false)) else DisplayServer.WINDOW_MODE_WINDOWED)

func _write_preferences() -> void:
	var config := ConfigFile.new()
	AimPrefs.write(config)
	config.set_value("display", "limit_fps_60", _limit_fps)
	config.set_value("display", "fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_preferences_path().get_base_dir()))
	config.save(_preferences_path())

func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() != "headless":
		var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_write_preferences()
	_build_controls()

# Economia de combate (Gustavo, 27/10/2026): XP, nível e óbolos no painel de Senu.
const Economy = preload("res://scripts/economy/economy.gd")
const LOOT_XP := Color("8fd6c2")
const LOOT_COIN := Color("d9a35c")
var _loot_xp := 0
var _loot_coins := 0
var _loot_time := 0.0

## Chamado por port_demo.collect_loot; as coletas seguidas se somam numa linha só.
func loot_gained(kind: String, amount: int) -> void:
	if _loot_time <= 0:
		_loot_xp = 0
		_loot_coins = 0
	if kind == "xp": _loot_xp += amount
	else: _loot_coins += amount
	_loot_time = 2.4

func _draw_loot_ticker() -> void:
	var fade := clampf(_loot_time / .6, 0, 1)
	var x := 91.0
	if _loot_xp > 0:
		var gained := "+%d XP" % _loot_xp
		_text(gained, Vector2(x, 102), 14, Color(LOOT_XP, fade))
		x += font.get_string_size(gained, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18
	if _loot_coins > 0:
		_text("+%d %s" % [_loot_coins, Economy.CURRENCY], Vector2(x, 102), 14, Color(LOOT_COIN, fade))

# Casas (Gustavo, 27/10/2026): nome da casa no painel e Senu na porta, no mapa.
const HouseCatalog = preload("res://scripts/world/house_catalog.gd")

func _map_hero() -> Vector2:
	return game.call("map_position") if game.has_method("map_position") else game.player.position

# Loja e bálsamo (Gustavo, 27/10/2026): painel em scripts/ui/shop_panel.gd.
const ShopPanel = preload("res://scripts/ui/shop_panel.gd")
const ShopCatalog = preload("res://scripts/economy/shop_catalog.gd")
var shop_id := ""
var shop_greeting := ""

## Abre a loja de um lojista; Esc e "Voltar" devolvem ao jogo.
func show_shop(title: String, id: String, greeting: String) -> void:
	dialog_title = title
	shop_id = id
	shop_greeting = greeting
	_return_overlay = ""
	show_overlay("shop")

## Cargas de bálsamo acima do painel da arma, só depois do primeiro jarro.
func _draw_balm() -> void:
	var room := ShopCatalog.capacity(game.store.data, "balsamo")
	if room <= 0: return
	var full := ShopCatalog.charges(game.store.data, "balsamo")
	_hud_shade(Rect2(30, 420, 34 + room * 18, 30))
	for slot in range(room):
		var center := Vector2(40 + slot * 18, 439)
		if _pixel_icon("balsamo_cheio" if slot < full else "balsamo_vazio", center + Vector2(0, -3), 13.5): continue
		var tint := Color("b47a4a") if slot < full else Color("2b3a38")
		draw_circle(center, 6, tint.darkened(.35))
		draw_circle(center, 4.5, tint)
		draw_rect(Rect2(center + Vector2(-2, -11), Vector2(4, 5)), tint.darkened(.2))
	_key_badge(Vector2(42 + room * 18, 436), "R")

## A faint feathered wash keeps text readable over bright floor tiles, with no
## boxed panels or nested gold borders on the playfield.
func _hud_shade(rect: Rect2, opacity: float = 1.0) -> void:
	for ring in range(8, -1, -1):
		draw_rect(rect.grow(ring * 1.5), Color(INK, .025 * opacity))

func _ribbon(rect: Rect2, color: Color) -> void:
	var p := rect.position
	var e := rect.end
	var cut := minf(4, rect.size.x * .5)
	draw_colored_polygon(PackedVector2Array([p + Vector2(cut, 0), Vector2(e.x - cut, p.y), Vector2(e.x, p.y + rect.size.y * .5), e - Vector2(cut, 0), Vector2(p.x + cut, e.y), Vector2(p.x, p.y + rect.size.y * .5)]), color)


# HUD hermético compacto (13/12/2026): só vida/nível e arma ficam fixos;
# números, moedas, Nous, nome do lugar e nome da arma aparecem quando mudam.
var _health_trail := 1.0
var _trail_hold := 0.0
var _last_health := -1
var _vitals_time := 0.0
var _counters_time := 0.0
var _last_coins := -1
var _last_fragments := -1
var _area_last := ""
var _area_time := 0.0
var _weapon_last := ""
var _weapon_time := 0.0
var _ready_flash := 0.0
var _power_cooling := false

## A barra das Irmãs clareia com um sinal ou Senu por baixo, e volta um instante depois.
const BAR_FAINT := .3
const BAR_AREAS := [Rect2(236, 436, 488, 14), Rect2(405, 410, 150, 26)]
var _bar_alpha := 1.0
var _bar_hold := 0.0

func _tick_bar(delta: float) -> void:
	_bar_hold = .35 if _under_bar() else maxf(0, _bar_hold - delta)
	_bar_alpha = move_toward(_bar_alpha, BAR_FAINT if _bar_hold > 0 else 1.0, delta * (6.0 if _bar_hold > 0 else 2.5))

func _under_bar() -> bool:
	if not game.has_method("world_to_ui"): return false
	var sister := Sisters.boss(game)
	var signs: Variant = sister.get("signs") if sister != null else null
	var corner: Vector2 = game.world_to_ui(Vector2.ZERO)
	var zoom: Vector2 = game.world_to_ui(Vector2.ONE) - corner
	var senu := Rect2(game.player.global_position + Vector2(-14, -60), Vector2(28, 64))
	for area: Rect2 in BAR_AREAS:
		var world := Rect2((_offset + area.position * _factor - corner) / zoom, area.size * _factor / zoom)
		if world.intersects(senu) or (is_instance_valid(signs) and signs.touches(world)): return true
	return false

func _tick_hud(delta: float) -> void:
	if game == null or not is_instance_valid(game.player) or game.get("store") == null: return
	if overlay in ["intro", "new_journey"]: return
	var hero = game.player
	var data: Dictionary = game.store.data
	var ratio := clampf(float(hero.health) / maxf(1, hero.max_health), 0, 1)
	if _last_health >= 0 and hero.health != _last_health:
		_vitals_time = 3.0
		if hero.health < _last_health: _trail_hold = .45
	_last_health = hero.health
	if ratio >= _health_trail: _health_trail = ratio
	elif _trail_hold > 0: _trail_hold -= delta
	else: _health_trail = maxf(ratio, _health_trail - delta * .6)
	var coins := Economy.coins(data)
	var fragments := int(data.get("fragments", 0))
	if (_last_coins >= 0 and coins != _last_coins) or (_last_fragments >= 0 and fragments != _last_fragments): _counters_time = 3.5
	_last_coins = coins
	_last_fragments = fragments
	var area := _area_name()
	if area != _area_last:
		_area_last = area
		_area_time = 4.0
	# O título da sala sai de cena assim que as Irmãs começam: a entrada delas não divide a tela.
	if Sisters.active(game):
		_area_time = maxf(0, minf(_area_time, 1.0) - delta * 2.0)
		_tick_bar(delta)
	var weapon = hero.equipped_weapon()
	if weapon != null and Families.display_name(game.store.data, weapon) != _weapon_last:
		_weapon_last = Families.display_name(game.store.data, weapon)
		_weapon_time = 3.0
	var cooling: bool = hero.power_cooldown_remaining > 0
	if _power_cooling and not cooling: _ready_flash = .45
	_power_cooling = cooling
	if overlay != "": return
	for key in ["_vitals_time", "_counters_time", "_area_time", "_weapon_time", "_ready_flash"]:
		set(key, maxf(0, float(get(key)) - delta))

func _area_name() -> String:
	var area := "Porto dos Esquecidos"
	for room in PortLayout.ROOMS:
		if room["id"] == game.current_room: area = room["name"]
	var house_id := str(game.get("inside_house"))
	if HouseCatalog.HOUSES.has(house_id): area = HouseCatalog.HOUSES[house_id]["name"]
	area = CatacombsPlan.area_name(PortLayout.unproject(game.player.global_position), area, _area_last) if is_instance_valid(game.get("player")) else area
	area = LifeHousePlan.area_name(PortLayout.unproject(game.player.global_position), area, _area_last) if is_instance_valid(game.get("player")) else area
	if game.get("at_sea") == true or bool(game.get_meta("swimming", false)): area = SeaNames.at(game.player.global_position, _area_last)
	return area

## Sol hermético: o número do nível no centro e o anel de XP que se fecha.
func _sun_badge(center: Vector2, xp: float, level: int) -> void:
	if _hud_icons.has("sol"): _pixel_sun(center, xp)
	else:
		draw_circle(center, 24, Color(INK, .55))
		draw_arc(center, 24, 0, TAU, 48, Color(GOLD, .22), 2, true)
		if xp > 0: draw_arc(center, 24, -PI * .5, -PI * .5 + TAU * xp, 48, Color("b9c7a9"), 2.5, true)
		for index in range(8):
			var direction := Vector2.RIGHT.rotated(index * TAU / 8 + PI / 8)
			draw_line(center + direction * 12.5, center + direction * (18.0 if index % 2 == 0 else 16.0), Color(GOLD, .85), 1, true)
		draw_circle(center, 10.5, Color(INK, .9))
		draw_arc(center, 10.5, 0, TAU, 32, GOLD, 1, true)
	var label := str(level)
	var width := title_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(label, center + Vector2(-width * .5, 5), 14, IVORY, true)

func _skill_slot(rect: Rect2, key: String, remaining: float, _total: float) -> void:
	var frame := "moldura_arma" if rect.size.x > 40 else "moldura_selo"
	if not _pixel_icon(frame, rect.get_center(), rect.size.x, Color.WHITE if remaining <= 0 else Color(.62, .62, .62)):
		draw_rect(rect, Color(INK, .78))
		draw_rect(rect, Color(GOLD, .75 if remaining <= 0 else .35), false, 1)
	if remaining <= 0 and _ready_flash > 0 and key == "Q":
		var glow := 1.0 - _ready_flash / .45
		var frame_icon: Texture2D = _hud_icons.get(frame)
		if frame_icon == null: draw_rect(rect.grow(2 + glow * 4), Color(GOLD, _ready_flash / .45 * .8), false, 1.5)
		else:
			# Brilho de "pronta" em pixels inteiros, abrindo a partir da moldura de bronze.
			var whole := pixel_scale(_factor, frame_icon.get_size(), rect.size.x)
			var box := frame_icon.get_size() * whole
			var edge := Rect2((_offset + rect.get_center() * _factor - box * .5).floor(), box).grow(roundf(1 + glow * 5) * whole)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			draw_rect(edge, Color(GOLD, _ready_flash / .45 * .8), false, 2 * whole)
			draw_set_transform(_offset, 0, Vector2.ONE * _factor)

## Varredura no sentido horário: a parte escura é o que ainda falta recarregar.
func _slot_cooldown(rect: Rect2, remaining: float, total: float) -> void:
	if remaining <= 0: return
	# Com a moldura de bronze, a varredura escurece só o fundo, não o metal.
	if _hud_icons.has("moldura_arma"): rect = rect.grow(-3.5)
	var frac := clampf(remaining / total, 0, 1)
	var center := rect.get_center()
	var points := PackedVector2Array([center])
	var steps := 24
	var start := -PI * .5 + TAU * (1.0 - frac)
	for index in range(steps + 1):
		var angle := start + TAU * frac * index / steps
		var direction := Vector2(cos(angle), sin(angle))
		var reach := minf(rect.size.x * .5 / maxf(.001, absf(direction.x)), rect.size.y * .5 / maxf(.001, absf(direction.y)))
		points.append(center + direction * reach)
	if frac > .002: draw_colored_polygon(points, Color(INK, .62))
	var label := str(ceili(remaining))
	var point := 15 if rect.size.x > 40 else 12
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	_text(label, center + Vector2(-width * .5, point * .35), point, IVORY, true)

func _slot_key(rect: Rect2, key: String) -> void:
	_key_badge(rect.end - Vector2(5.5, 5.5), key)

## Placa da tecla: bronze em pixel art (v1) ou o quadrado de tinta anterior.
func _key_badge(center: Vector2, key: String) -> void:
	var badge := Rect2(center - Vector2(7.5, 7.5), Vector2(15, 15))
	if not _pixel_icon("tecla", center, 15):
		draw_rect(badge, Color(INK, .95))
		draw_rect(badge, Color(GOLD, .6), false, 1)
	var width := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_text(key, Vector2(center.x - width * .5, badge.position.y + 12), 11, IVORY)

## Escala inteira de um ícone v1: a mais perto de `room` unidades do HUD, nunca abaixo de 1.
static func pixel_scale(factor: float, native: Vector2, room: float) -> float:
	return maxf(1.0, roundf(room * factor / maxf(1.0, maxf(native.x, native.y))))

## Desenha um ícone v1 do HUD centrado em `center` (unidades do HUD), em pixels de tela.
## Devolve false quando o arquivo não existe, para o desenho anterior assumir.
func _pixel_icon(icon: String, center: Vector2, room: float, tint: Color = Color.WHITE) -> bool:
	var texture: Texture2D = _hud_icons.get(icon)
	if texture == null: return false
	_pixel_texture(texture, center, room, tint)
	return true

func _pixel_texture(texture: Texture2D, center: Vector2, room: float, tint: Color = Color.WHITE) -> void:
	var box := texture.get_size() * pixel_scale(_factor, texture.get_size(), room)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_texture_rect(texture, Rect2((_offset + center * _factor - box * .5).floor(), box), false, tint)
	draw_set_transform(_offset, 0, Vector2.ONE * _factor)

## Sol v1: a face em pixel art e o anel de XP recortado, em fatias, da textura do anel aceso.
func _pixel_sun(center: Vector2, xp: float) -> void:
	var face: Texture2D = _hud_icons["sol"]
	var box := face.get_size() * pixel_scale(_factor, face.get_size(), 48)
	var origin := (_offset + center * _factor - box * .5).floor()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# A face acompanha a hora: o sol vira lua à noite (clock_badge.gd).
	if not ClockBadge.draw(self, Rect2(origin, box)): draw_texture_rect(face, Rect2(origin, box), false)
	var ring: Texture2D = _hud_icons.get("sol_xp")
	if ring != null and xp >= 1: draw_texture_rect(ring, Rect2(origin, box), false)
	elif ring != null and xp > 0:
		var middle := origin + box * .5
		var steps := maxi(1, ceili(48 * xp))
		var white := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		var last := middle + Vector2.UP * box.x
		for index in range(1, steps + 1):
			var angle := -PI * .5 + TAU * xp * index / steps
			var point := middle + Vector2(cos(angle), sin(angle)) * box.x
			draw_primitive(PackedVector2Array([middle, last, point]), white, PackedVector2Array([Vector2(.5, .5), (last - origin) / box, (point - origin) / box]), ring)
			last = point
	draw_set_transform(_offset, 0, Vector2.ONE * _factor)

## Glifo de Mercúrio desenhado à mão para o Selo.
func _mercury(center: Vector2, color: Color) -> void:
	draw_arc(center + Vector2(0, -2), 4.5, 0, TAU, 20, color, 1.2, true)
	draw_arc(center + Vector2(0, -9), 4.5, .2, PI - .2, 14, color, 1.2, true)
	draw_line(center + Vector2(0, 2.5), center + Vector2(0, 10), color, 1.2, true)
	draw_line(center + Vector2(-3.5, 7), center + Vector2(3.5, 7), color, 1.2, true)

## Letreiro do lugar ao entrar: surge, fica e se apaga em 4 s.
func _draw_area_banner() -> void:
	var alpha := clampf((4.0 - _area_time) / .4, 0, 1) * clampf(_area_time / 1.0, 0, 1)
	_soft_text(_area_last, Vector2(480, 86), 54, Color(CornerNotice.LIGHT, alpha), .5)
	# Um traço fino que se abre a partir do centro, no lugar da faixa escura.
	var reach := 60.0 * smoothstep(0, .8, 4.0 - _area_time)
	for side in [-1, 1]:
		draw_polygon(PackedVector2Array([Vector2(480, 97), Vector2(480 + side * reach, 98), Vector2(480, 99)]), PackedColorArray([Color(CornerNotice.AMOUNT, alpha), Color(CornerNotice.AMOUNT, 0), Color(CornerNotice.AMOUNT, alpha)]))

func _draw_low_health(health: float) -> void:
	# Faixas sobrepostas: mais densas na borda, somem em direção ao centro.
	var strength := (1.0 - health / .25) * .5 + .5
	var pulse := .75 + .25 * sin(_menu_clock * 4.2)
	var color := Color(.6, .05, .04, .045 * strength * pulse)
	for ring in range(16):
		var depth := 4.0 * (ring + 1)
		draw_rect(Rect2(0, 0, 960, depth), color)
		draw_rect(Rect2(0, 540 - depth, 960, depth), color)
		draw_rect(Rect2(0, depth, depth, 540 - depth * 2), color)
		draw_rect(Rect2(960 - depth, depth, depth, 540 - depth * 2), color)


# Virada de folha entre abas do caderno (13/12/2026).
const PageTurn = preload("res://scripts/ui/notebook_page_turn.gd")
var _page_turn: Dictionary = {}
## Capturas de QA desligam a virada para fotografar a página já pousada.
var page_turn_enabled := true

func _tab_order(mode: String) -> int:
	if mode == "controls": mode = "settings"
	for index in range(Notebook.TABS.size()):
		if Notebook.TABS[index][0] == mode: return index
	return 0

# Carta das Margens em tela cheia (13/12/2026), aberta por M ou pelo caderno.
const PortChart = preload("res://scripts/ui/port_chart.gd")
var _chart_return := ""

# --- Fase 2 (15/12/2026): menu da torre (scripts/ui/tower_panel.gd) ---
const TowerPanel = preload("res://scripts/ui/tower_panel.gd")
## Fase 3 (famílias de armas): nome e ícone da arma conforme o estágio.
const Families = preload("res://scripts/progression/weapon_families.gd")
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
var _stage_icons := {}

func _glyph_icon(glyph: String) -> Texture2D:
	if glyph == "": return null
	var file := Inscriptions.icon_file(glyph)
	if not _stage_icons.has(file):
		var path := ICONS_V1 + file + ".png"
		_stage_icons[file] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _stage_icons[file]

func _stage_weapon_icon(data: Dictionary, weapon: Resource) -> Texture2D:
	var file := Families.icon_file(data, weapon.id, 48)
	if file != "" and not _stage_icons.has(file):
		var path := ICONS_V1 + file + ".png"
		_stage_icons[file] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var icon: Texture2D = _stage_icons.get(file)
	return icon if icon != null else _weapon_icons[weapon.category]
# --- Árvore das Emanações em tela própria (15/12/2026): scripts/ui/emanations_screen.gd ---
const EmanationsScreen = preload("res://scripts/ui/emanations_screen.gd")
## Para onde a tela da árvore volta com Esc: "tower" (aberta pelo totem) ou o jogo ("").
var _tree_return := ""
