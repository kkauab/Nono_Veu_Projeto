extends Control
## Caderno de pausa v2 (16/12/2026): livro em pixel art (assets/ui/caderno_v2/livro_caderno.png),
## fitas de marcador à esquerda e páginas desenhadas no design de 1920 × 1080 (ver notebook_ink.gd).
## As páginas Senu, Ajustes/Controles e Sair são desenhadas aqui; Missões, Mapa e Inventário vêm dos
## seus scripts. Texto em pixels da janela, tamanhos em notebook_ink.gd
## (20 no fólio, 32 no que se lê, 48 e 64 nos títulos).
const INK := Color("30291e")
const FADED := Color("766248")
const GOLD := Color("b6975f")
const BOOK_IMAGE := preload("res://assets/ui/caderno_v2/livro_caderno.png")
const Journal = preload("res://scripts/ui/quest_journal_book.gd")
const Inventory = preload("res://scripts/ui/inventory_book_page.gd")
const MapPage = preload("res://scripts/ui/notebook_map_page.gd")
const NotesPage = preload("res://scripts/ui/notebook_notes_page.gd")
const SkinsPage = preload("res://scripts/ui/notebook_skins_page.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const Catalog = preload("res://scripts/economy/shop_catalog.gd")
const FramePacing = preload("res://scripts/core/frame_pacing.gd")
const Style = preload("res://scripts/ui/notebook_style.gd")
const Ink = preload("res://scripts/ui/notebook_ink.gd")
const PaperScroll = preload("res://scripts/ui/notebook_scroll.gd")
const Sheet = preload("res://scripts/progression/senu_sheet.gd")
const Families = preload("res://scripts/progression/weapon_families.gd")
const Souls = preload("res://scripts/progression/soul_abilities.gd")
const AimPrefs = preload("res://scripts/core/aim_prefs.gd")
const TAB_ICONS := {"pause": "senu", "journal": "missoes", "map": "mapa", "notes": "anotacoes", "inventory": "inventario", "skins": "vestes", "settings": "configuracoes", "exit": "sair"}
const TAB_ICON_PATH := "res://assets/ui/icones_v1/caderno/aba_%s.png"
const TABS := [["pause", "Senu", "diamond"], ["journal", "Missões", "journal"], ["map", "Mapa", "map"], ["notes", "Anotações", "notes"], ["inventory", "Inventário", "inventory"], ["skins", "Vestes", "skins"], ["settings", "Ajustes", "settings"], ["exit", "Sair", "exit"]]
## Áreas do design (D): margens de texto de cada página e o número de página (fólio).
const LEFT_X := 316.0
const RIGHT_X := 1016.0
const COLUMN := 572.0
const TOP := 84.0
const PAGE_BOTTOM := 860.0
const FOLIO_Y := 880.0
const FOLIOS := {"pause": 1, "journal": 3, "map": 5, "notes": 7, "inventory": 9, "skins": 11, "settings": 13, "controls": 13, "exit": 15}
const BRANCH_INK := {"vontade": Color("7d3a26"), "materia": Color("5f6a44"), "intelecto": Color("46496e")}
var hud: Control
var game: Node2D
var page := "pause"
var _ui_scale := 1.0
var _serif: Font
var _entry_focus: Button
var _tab_icons := {}
var _close_text := "Continuar jornada"
var _weapon_page: ScrollContainer

func configure(owner_hud: Control, mode: String) -> void:
	hud = owner_hud
	game = hud.game
	page = mode
	_ui_scale = hud._factor
	_serif = hud.title_font
	position = hud._offset
	size = Vector2(960, 540) * _ui_scale
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	name = "PauseNotebook"
	_build_tabs()
	# Lacre no pé do livro: "Esc Continuar jornada" (ou "Fechar caderno" quando veio do título/torre).
	_close_text = "Continuar jornada" if str(hud.get("_book_return_to")) == "" else "Fechar caderno"
	var close := _ink_button("NotebookClose", _close_rect(), hud._back)
	close.tooltip_text = "Esc · " + _close_text
	match page:
		"pause":
			_entry_focus = close
			_weapon_page = PaperScroll.new()
			_weapon_page.setup("WeaponScroll", Rect2(RIGHT_X, TOP, COLUMN, PAGE_BOTTOM - TOP), _ui_scale, _paint_weapon)
			add_child(_weapon_page)
		"journal":
			var journal := Journal.new()
			journal.embedded = true
			add_child(journal)
			journal.configure(hud)
		"inventory": Inventory.build(self)
		"map":
			var chart := MapPage.new()
			add_child(chart)
			chart.configure(self)
		"notes":
			var notes := NotesPage.new()
			add_child(notes)
			notes.configure(self)
		"skins":
			var skins := SkinsPage.new()
			add_child(skins)
			skins.configure(self)
		"settings", "controls": _settings_page()
		"exit": _exit_page()
	# Page roots fill the spread; the binding's navigation must stay on top.
	for child in get_children():
		if str(child.name).begins_with("NotebookTab_") or child.name == "NotebookClose":
			move_child(child, get_child_count() - 1)
	if _entry_focus != null: _focus_entry.call_deferred()
	queue_redraw()

func _focus_entry() -> void:
	if is_instance_valid(_entry_focus) and _entry_focus.is_inside_tree(): _entry_focus.grab_focus()

# ---------------------------------------------------------------- encadernação

## Fita no design: a ativa avança para a esquerda; o nome da página é o título grande dela.
func _ribbon_rect(index: int, active: bool) -> Rect2:
	var y := 120.0 + index * 66.0 + (110.0 if TABS[index][0] == "exit" else 0.0)
	return Rect2(72, y, 144, 56) if active else Rect2(112, y, 104, 56)

func _close_rect() -> Rect2:
	var w := 12.0 + 76.0 + 16.0 + Ink.width(self, _ui_scale, _close_text, Ink.BODY) + 22.0
	return Rect2(960 - w * .5, 998, w, 60)

func _build_tabs() -> void:
	for index in range(TABS.size()):
		var tab: Array = TABS[index]
		var target: String = tab[0]
		var button := _ink_button("NotebookTab_" + target, _ribbon_rect(index, _tab_active(target)), func(): hud.show_overlay(target))
		button.tooltip_text = tab[1]
		var path: String = TAB_ICON_PATH % TAB_ICONS.get(target, "")
		if ResourceLoader.exists(path): _tab_icons[target] = load(path) as Texture2D

## Botão sem texto próprio: a área de toque; o desenho (texto em pixels da janela) é feito no _draw.
func _ink_button(button_name: String, design: Rect2, callback: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	var rect := Ink.logical(design)
	button.position = rect.position * _ui_scale
	button.size = rect.size * _ui_scale
	button.set_meta("design_rect", design)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	button.focus_entered.connect(queue_redraw)
	button.focus_exited.connect(queue_redraw)
	add_child(button)
	return button

func _hot(button_name: String) -> bool:
	var button := get_node_or_null(button_name) as Button
	return button != null and (button.is_hovered() or button.has_focus())

## Largura da fita em pixels de tela: múltiplo inteiro do ícone, para os pixels não borrarem.
static func tab_icon_width(icon: Texture2D, ui_scale: float) -> int:
	return icon.get_width() * int(maxf(1.0, floorf(18.0 * ui_scale / icon.get_width() + .001)))

func _tab_active(target: String) -> bool:
	return target == page or (page == "controls" and target == "settings")

func _ready() -> void:
	# Agora que o nó está na árvore, a largura do lacre usa a medida real do texto.
	var close := get_node_or_null("NotebookClose") as Button
	if close != null:
		var rect := Ink.logical(_close_rect())
		close.position = rect.position * _ui_scale
		close.size = rect.size * _ui_scale
		close.set_meta("design_rect", _close_rect())

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _ui_scale)
	# O mundo pausado continua visível ao fundo, escurecido, com vinheta nas bordas.
	draw_rect(Rect2(0, 0, 960, 540), Color(.02, .045, .055, .78))
	for step in range(10):
		var inset := float(step) * 9.0
		draw_rect(Rect2(inset, inset, 960 - inset * 2, 540 - inset * 2), Color(0, 0, 0, .045), false, 9)
	Ink.begin(self, _ui_scale)
	# Fitas atrás da capa: só a ponta aparece à esquerda do livro.
	for index in range(TABS.size()):
		var target: String = TABS[index][0]
		var active := _tab_active(target)
		var rect := _ribbon_rect(index, active)
		var hot := _hot("NotebookTab_" + target)
		if hot and not active: rect = Rect2(rect.position.x - 16, rect.position.y, rect.size.x + 16, rect.size.y)
		var color: Color = Style.RIBBONS.get(target, GOLD)
		if not active and not hot: color = color.darkened(.38)
		var body := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.position.x + 14, rect.get_center().y)])
		draw_colored_polygon(body, color)
		draw_rect(Rect2(rect.position.x + 2, rect.position.y, rect.size.x - 2, 2), Color(1, .93, .78, .18))
		Ink.icon(self, _ui_scale, _tab_icons.get(target), Vector2(rect.position.x + (64 if active else 50), rect.get_center().y), 48, Color("fff1cf") if active or hot else Color(1, .9, .72, .7))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _ui_scale)
	draw_texture_rect(BOOK_IMAGE, Rect2(0, 0, 960, 540), false)
	Ink.begin(self, _ui_scale)
	match page:
		"pause": _draw_senu()
		"settings", "controls": _draw_settings()
		"exit": _draw_exit()
		"inventory": Inventory.draw_page(self)
	if page in ["pause", "settings", "controls", "exit", "journal", "inventory", "map", "notes", "skins"]:
		var folio: int = FOLIOS.get(page, 1)
		Ink.text(self, _ui_scale, "— %d —" % folio, Vector2(252, FOLIO_Y), Ink.SMALL, Ink.NOTE, false, 1, 700)
		Ink.text(self, _ui_scale, "— %d —" % (folio + 1), Vector2(952, FOLIO_Y), Ink.SMALL, Ink.NOTE, false, 1, 700)
	_draw_close()

func _draw_close() -> void:
	var button := get_node_or_null("NotebookClose") as Button
	if button == null: return
	var rect: Rect2 = button.get_meta("design_rect")
	var hot := _hot("NotebookClose")
	draw_rect(Rect2(rect.position + Vector2(0, 4), rect.size), Color("3f1b10"))
	draw_rect(rect, Color("86412b") if hot else Ink.SEAL)
	Ink.frame(self, rect, Color("c49a5c") if hot else Color("3f1b10"), Color(0, 0, 0, 0))
	draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(rect.size.x - 4, 2)), Color("8c4a33"))
	var key := Rect2(rect.position + Vector2(12, 9), Vector2(76, 42))
	Ink.frame(self, key, Color("c49a5c"), Color(0, 0, 0, 0))
	Ink.text(self, _ui_scale, "Esc", Vector2(key.position.x, key.position.y + 5), Ink.BODY, Ink.SEAL_LIGHT, false, 1, key.size.x)
	Ink.text(self, _ui_scale, _close_text, Vector2(key.end.x + 16, rect.position.y + 14), Ink.BODY, Color("fff3d4") if hot else Ink.SEAL_LIGHT)

# ---------------------------------------------------------------- I · Senu

func _draw_senu() -> void:
	var data: Dictionary = game.store.data
	var hero = game.player
	var right := LEFT_X + COLUMN
	# Valores que a página desenhou de fato, por bloco da ficha (o desenho não deixa Labels para os testes).
	# "arma" é preenchido pela coluna da direita, que se redesenha por conta própria.
	var drawn := {"corpo": {}, "arma": get_meta("sheet_drawn", {}).get("arma", {}), "build": {}}
	set_meta("sheet_drawn", drawn)
	var body: Dictionary = Sheet.body(hero, data)
	var rows := {}
	var extras := []
	for row in body["rows"]:
		if row[0] in ["Alma", "Resistência"]: extras.append(row)
		else: rows[row[0]] = row
	# Selo de nível, na ponta do título.
	var badge := Rect2(right - 112, 80, 112, 112)
	Ink.page_title(self, _ui_scale, "SENU", "Discípulo · em busca de Iri", Vector2(LEFT_X, 80), badge.position.x - 14)
	Ink.frame(self, badge, Ink.FRAME, Color(0, 0, 0, 0))
	Ink.frame(self, badge.grow(-5), GOLD, Color(0, 0, 0, 0))
	Ink.text(self, _ui_scale, "NÍVEL", Vector2(badge.position.x, 92), Ink.BODY, Ink.NOTE, false, 1, badge.size.x)
	Ink.text(self, _ui_scale, str(Economy.level(data)), Vector2(badge.position.x, 128), Ink.TITLE, Ink.INK, true, 1, badge.size.x)
	# Experiência.
	var level := Economy.level(data)
	var progress := Economy.level_progress(Economy.xp(data))
	var xp_text := "máximo" if level >= Economy.MAX_LEVEL else "%d / %d" % [progress.x, progress.y]
	var fraction := 1.0 if level >= Economy.MAX_LEVEL else float(progress.x) / maxf(1.0, float(progress.y))
	_gauge("XP", xp_text, fraction, GOLD, Vector2(LEFT_X, 208), right, self)
	# Corpo: valor à direita e, quando cabe, a origem dele ao lado do nome.
	Ink.heading(self, _ui_scale, "Corpo", Vector2(LEFT_X, 258), right, Ink.INK)
	var y := 300.0
	for key in ["Vida máxima", "Proteção", "Esquiva", "Bálsamos"]:
		if not rows.has(key): continue
		var row: Array = rows[key]
		y += Ink.record(self, _ui_scale, str(row[0]), str(row[1]), str(row[2]), Vector2(LEFT_X, y), right, Ink.INK, 38) + 4.0
		drawn["corpo"][row[0]] = str(row[1])
	# Alma (fase 5), resistências e o que mais o corpo tiver.
	for row in extras:
		y += Ink.ledger(self, _ui_scale, str(row[0]), str(row[1]), Vector2(LEFT_X, y), right, Ink.INK, 38) + 4.0
	# Caminho: Nous gastos por ramo.
	y += 8.0
	Ink.heading(self, _ui_scale, "Caminho", Vector2(LEFT_X, y), right, Ink.INK)
	y += 42.0
	var spent := Sheet.spent_by_branch(data)
	var learned := false
	for branch in ["vontade", "materia", "intelecto"]:
		if spent[branch] > .001: learned = true
	if learned:
		for branch in ["vontade", "materia", "intelecto"]:
			var amount: float = spent[branch]
			var color: Color = BRANCH_INK[branch]
			Ink.text(self, _ui_scale, Sheet.BRANCHES[branch], Vector2(LEFT_X, y), Ink.BODY)
			var filled := clampi(roundi(amount), 0, 10)
			for pip in range(10):
				var box := Rect2(LEFT_X + 158 + pip * 25, y + 6, 20, 20)
				if pip < filled: draw_rect(box, color)
				Ink.frame(self, box, color if pip < filled else Ink.LEAD, Color(0, 0, 0, 0))
			var amount_text := "%s Nous" % Sheet._num(amount)
			Ink.text(self, _ui_scale, amount_text, Vector2(right - Ink.width(self, _ui_scale, amount_text, Ink.BODY), y), Ink.BODY)
			drawn["build"][Sheet.BRANCHES[branch]] = amount_text
			y += 38.0
	else:
		Ink.text(self, _ui_scale, "Nenhuma Emanação aprendida ainda.", Vector2(LEFT_X, y), Ink.BODY, Ink.NOTE)
		y += 42.0
	var build: Dictionary = Sheet.build(data)
	for row in build["rows"]:
		if row[0] == "Nous":
			var nous_text := "%s · %s" % [row[1], row[2]]
			y += 4.0 + Ink.ledger(self, _ui_scale, "Nous", nous_text, Vector2(LEFT_X, y + 4), right, Ink.INK, 38)
			drawn["build"]["Nous"] = nous_text
	# A epígrafe fecha a página enquanto a ficha deixa espaço.
	if y + 100.0 <= PAGE_BOTTOM:
		y += 24.0
		y += Ink.paragraph(self, _ui_scale, "“Entre ruínas e silêncios, ainda caminho.”", Vector2(LEFT_X, y), COLUMN, Ink.BODY, Ink.NOTE, 38)
	# Os testes de layout conferem que a ficha termina antes do número da página.
	set_meta("senu_bottom", y)
	if _weapon_page != null: Ink.scroll_mark(self, _weapon_page.get_meta("design_rect"), _weapon_page)

## Rótulo, barra de tinta e valor numa linha.
func _gauge(label: String, value: String, fraction: float, fill: Color, at: Vector2, right: float, canvas: CanvasItem) -> void:
	var label_w := Ink.text(canvas, _ui_scale, label, at, Ink.BODY)
	var value_w := Ink.width(canvas, _ui_scale, value, Ink.BODY)
	Ink.text(canvas, _ui_scale, value, Vector2(right - value_w, at.y), Ink.BODY)
	Ink.bar(canvas, Rect2(at.x + label_w + 14, at.y + 4, right - at.x - label_w - value_w - 28, 26), fraction, fill)

func _paint_weapon(canvas: Control) -> float:
	var drawn: Dictionary = get_meta("sheet_drawn", {}).get("arma", {})
	return _draw_weapon(canvas, game.store.data, game.player, drawn)

## A arma na mão, na coluna que rola (origem em RIGHT_X, TOP).
func _draw_weapon(canvas: Control, data: Dictionary, hero: Node, drawn: Dictionary) -> float:
	var definition = hero.equipped_weapon()
	var rows := {}
	var order := []
	for row in Sheet.weapon(hero, data)["rows"]:
		rows[row[0]] = row
		order.append(row[0])
	Ink.heading(canvas, _ui_scale, "Arma na mão", Vector2.ZERO, COLUMN)
	var holder := Rect2(0, 44, 152, 152)
	Ink.frame(canvas, holder, Ink.FRAME)
	var texture := Inventory.icon_for_side(Families.icon_key(data, str(definition.id)), 144)
	Ink.icon(canvas, _ui_scale, texture, holder.get_center(), 144)
	var x := holder.end.x + 22
	var title := str(rows["Arma"][1]) if rows.has("Arma") else str(definition.display_name)
	var y := 46.0 + Inventory.draw_name(canvas, _ui_scale, title, Vector2(x, 46), COLUMN - x)
	drawn["Arma"] = title
	if rows.has("Família"):
		y += 4.0 + Ink.paragraph(canvas, _ui_scale, "%s · %s" % [rows["Família"][1], rows["Família"][2]], Vector2(x, y + 4), COLUMN - x, Ink.BODY, Ink.NOTE, 36)
	y = maxf(y, holder.end.y) + 12.0
	# Estágio II com Domínio ainda a encher é a ficha mais longa: entrelinha mais justa.
	var tight := rows.has("Domínio") and order.any(func(key): return str(key).begins_with("Estágio "))
	var leading := 34.0 if tight else 36.0
	if rows.has("Domínio"):
		var parts := str(rows["Domínio"][1]).split("/")
		var done := parts[0].strip_edges().to_float() if parts.size() == 2 else 0.0
		var goal := parts[1].strip_edges().to_float() if parts.size() == 2 else 1.0
		var tone := Families.accent(str(definition.id), Families.stage(data, str(definition.id)))
		_gauge("Domínio", str(rows["Domínio"][1]), done / maxf(1.0, goal), tone if tone.a > 0 else Color("3f6660"), Vector2(0, y), COLUMN, canvas)
		y += leading
		y += Ink.paragraph(canvas, _ui_scale, str(rows["Domínio"][2]), Vector2(20, y), COLUMN - 20, Ink.BODY, Ink.NOTE, leading) + (2.0 if tight else 6.0)
	# Golpe.
	Ink.heading(canvas, _ui_scale, "Golpe", Vector2(0, y), COLUMN, Ink.INK)
	y += leading + 4.0
	var stage_row: Array = []
	for key in order:
		if key in ["Arma", "Família", "Domínio"]: continue
		var row: Array = rows[key]
		if str(key).begins_with("Estágio "):
			stage_row = row
			continue
		y += Ink.record(canvas, _ui_scale, str(row[0]), str(row[1]), str(row[2]), Vector2(0, y), COLUMN, Ink.INK, leading) + (1.0 if tight else 5.0)
		drawn[row[0]] = str(row[1])
	if not stage_row.is_empty():
		var label := str(stage_row[0]).to_upper()
		var gain := "%s · %s" % [label, stage_row[1]]
		var lines := Ink.wrap_lines(canvas, _ui_scale, gain, COLUMN - 28, Ink.BODY)
		var box := Rect2(0, y + 2, COLUMN, 12 + lines.size() * leading)
		Ink.frame(canvas, box, Color("3f6660"), Color(.25, .4, .38, .10))
		Ink.paragraph(canvas, _ui_scale, gain, box.position + Vector2(14, 6), COLUMN - 28, Ink.BODY, Ink.INK, leading)
		# O nome do estágio por cima das mesmas letras, na cor dele.
		Ink.text(canvas, _ui_scale, label, box.position + Vector2(14, 6), Ink.BODY, Color("3f6660"))
		y = box.end.y
	set_meta("weapon_bottom", TOP + y)
	return y

# ---------------------------------------------------------------- IX · Ajustes e controles

const MOVEMENT := [[["W", "A", "S", "D"], "Andar"], [["Shift"], "Correr"], [["Espaço"], "Rolar / esquivar"], [["E"], "Interagir / recolher"], [["M", "N", "T"], "Mapa / missões / árvore"], [["Esc"], "Abrir / fechar o caderno"]]
const COMBAT := [[["J"], "Ataque leve"], [["F"], "Ataque forte"], [["K"], "Aparar"], [["Q"], "Poder da arma"], [["Tab"], "Trocar arma encontrada"], [["R"], "Usar bálsamo"], [["C"], "Selo de Mercúrio*"]]
const TOGGLE_Y := [232.0, 288.0]
const TOGGLE_H := 52.0
const CHOICE_Y := [402.0, 488.0, 574.0]
const CHOICE_H := 46.0
const KEY_ROW := 41.0

func _settings_page() -> void:
	_entry_focus = _ink_button("NotebookFullscreen", Rect2(LEFT_X, TOGGLE_Y[0], COLUMN, TOGGLE_H), hud._toggle_fullscreen)
	_ink_button("NotebookFrameLimit", Rect2(LEFT_X, TOGGLE_Y[1], COLUMN, TOGGLE_H), func():
		hud._limit_fps = not hud._limit_fps
		FramePacing.apply(hud._limit_fps)
		hud._write_preferences()
		hud._build_controls())
	for choice in _aim_choices():
		for index in range(choice["options"].size()):
			var value: Variant = choice["options"][index][0]
			_ink_button(_choice_name(choice, index), _choice_rect(choice, index), func():
				AimPrefs.choose(choice["key"], value)
				hud._write_preferences()
				queue_redraw())
	# Os controles ficam na página da direita; o modo "controls" abre esta mesma página.
	_ink_button("NotebookControls", Rect2(RIGHT_X, TOP - 4, COLUMN, 38), func(): hud.show_overlay("controls"))

func _draw_settings() -> void:
	var right := LEFT_X + COLUMN
	Ink.page_title(self, _ui_scale, "AJUSTES", "Guardados neste computador.", Vector2(LEFT_X, 80), right)
	Ink.heading(self, _ui_scale, "Tela", Vector2(LEFT_X, 190), right, Ink.INK)
	var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_toggle("NotebookFullscreen", "Tela cheia", fullscreen, TOGGLE_Y[0], "ativada", "desativada")
	_toggle("NotebookFrameLimit", "Limite de 60 quadros", bool(hud._limit_fps), TOGGLE_Y[1], "ativado", "desativado")
	Ink.heading(self, _ui_scale, "Mira", Vector2(LEFT_X, 360), right, Ink.INK)
	for choice in _aim_choices(): _draw_choice(choice)
	Ink.heading(self, _ui_scale, "Jornada", Vector2(LEFT_X, 676), right, Ink.INK)
	var warning := "O progresso de Senu é gravado somente ao meditar em uma torre de salvamento."
	var lines := Ink.wrap_lines(self, _ui_scale, warning, COLUMN - 72, Ink.BODY)
	var box := Rect2(LEFT_X, 718, COLUMN, 24 + lines.size() * 40)
	Ink.frame(self, box, Ink.SEAL, Color(.44, .2, .13, .08))
	Ink.diamond(self, box.position + Vector2(28, 32), 11, Ink.SEAL)
	Ink.paragraph(self, _ui_scale, warning, box.position + Vector2(56, 16), COLUMN - 72, Ink.BODY, Ink.INK)
	# Controles.
	var r_right := RIGHT_X + COLUMN
	Ink.heading(self, _ui_scale, "Controles · movimento", Vector2(RIGHT_X, TOP), r_right, Ink.INK if page == "controls" or _hot("NotebookControls") else Ink.NOTE)
	var y := TOP + 42.0
	# Com a segunda alma (o Sheut, 29/12/2026) a página não cabe: as linhas se aproximam 3 px.
	var souls := _soul_keys()
	var row := KEY_ROW - (3.0 if souls.size() > 1 else 0.0)
	for entry in MOVEMENT:
		_key_row(entry[0], entry[1], y, r_right)
		y += row
	y += 6.0
	Ink.heading(self, _ui_scale, "Combate", Vector2(RIGHT_X, y), r_right, Ink.INK)
	y += 42.0
	for entry in COMBAT + souls:
		_key_row(entry[0], entry[1], y, r_right)
		y += row
	y += 4.0 + Ink.paragraph(self, _ui_scale, "O mouse mira: esquerdo ataca, direito apara. Setas também andam. * Aprenda essa Emanação antes.", Vector2(RIGHT_X, y + 4), COLUMN, Ink.BODY, Ink.NOTE, 36)
	set_meta("controls_bottom", y)

## Teclas das almas já recuperadas (o Ren). Antes disso a linha não aparece, para não entregar o segredo.
func _soul_keys() -> Array:
	var rows: Array = []
	for id in Souls.SOULS:
		if Souls.has(game.store.data, id): rows.append([[Souls.SOULS[id]["key"]], Souls.title(id)])
	return rows

## As três escolhas da mira: cada opção é um botão próprio, e a marcada fica preenchida.
func _aim_choices() -> Array:
	return [{"key": "body", "label": "O corpo segue", "y": CHOICE_Y[0], "options": _pairs(AimPrefs.BODIES)},
		{"key": "mark", "label": "Marca", "y": CHOICE_Y[1], "options": _pairs(AimPrefs.MARKS)},
		{"key": "assist", "label": "Ajuda de mira", "y": CHOICE_Y[2], "options": [[true, "Ligada"], [false, "Desligada"]]}]

func _pairs(names: Dictionary) -> Array:
	return names.keys().map(func(id): return [id, names[id]])

func _choice_name(choice: Dictionary, index: int) -> String:
	return "NotebookAim_%s_%d" % [choice["key"], index]

func _choice_rect(choice: Dictionary, index: int) -> Rect2:
	var count: int = choice["options"].size()
	var width := (COLUMN - 8.0 * (count - 1)) / count
	return Rect2(LEFT_X + index * (width + 8.0), choice["y"] + 34.0, width, CHOICE_H)

func _draw_choice(choice: Dictionary) -> void:
	Ink.text(self, _ui_scale, choice["label"], Vector2(LEFT_X, choice["y"]), Ink.BODY, Ink.NOTE)
	for index in range(choice["options"].size()):
		var rect := _choice_rect(choice, index)
		var chosen: bool = AimPrefs.value(choice["key"]) == choice["options"][index][0]
		var hot := _hot(_choice_name(choice, index))
		Ink.frame(self, rect, Color("5e4423") if chosen or hot else Ink.RULE, Color("5f6a44") if chosen else Color(.47, .33, .16, .16 if hot else .06))
		var label := Ink.fitting(self, _ui_scale, [choice["options"][index][1]], rect.size.x - 12, Ink.BODY)
		Ink.text(self, _ui_scale, label, rect.position + Vector2(0, 6), Ink.BODY, Color("f4e8c8") if chosen else Ink.INK, false, 1, rect.size.x)

func _toggle(button_name: String, label: String, on: bool, y: float, on_text: String, off_text: String) -> void:
	var rect := Rect2(LEFT_X, y, COLUMN, TOGGLE_H)
	var olive := Color("5f6a44")
	var hot := _hot(button_name)
	Ink.frame(self, rect, olive if on else (Ink.FRAME if hot else Ink.RULE), Color(.37, .42, .27, .12) if on else Color(.47, .33, .16, .12 if hot else .06))
	var box := Rect2(rect.position + Vector2(16, 10), Vector2(32, 32))
	if on:
		draw_rect(box, Color("5e4423"))
		draw_rect(box.grow(-2), Color("dccaa3"))
		draw_rect(box.grow(-7), olive)
	else:
		Ink.frame(self, box, Ink.FRAME, Color(0, 0, 0, 0))
	Ink.text(self, _ui_scale, label, rect.position + Vector2(62, 10), Ink.BODY)
	var room := rect.size.x - 62 - 32 - Ink.width(self, _ui_scale, label, Ink.BODY)
	var state := Ink.fitting(self, _ui_scale, [on_text if on else off_text, "sim" if on else "não"], room, Ink.BODY)
	Ink.text(self, _ui_scale, state, Vector2(rect.end.x - 16 - Ink.width(self, _ui_scale, state, Ink.BODY), rect.position.y + 10), Ink.BODY, olive if on else Ink.NOTE)

func _key_row(keys: Array, action: String, y: float, right: float) -> void:
	var x := RIGHT_X
	for index in range(keys.size()):
		if index > 0:
			x += Ink.text(self, _ui_scale, "/", Vector2(x + 2, y + 1), Ink.BODY, Ink.NOTE) + 4
		var w := maxf(38.0, Ink.width(self, _ui_scale, str(keys[index]), Ink.BODY) + 18)
		var cap := Rect2(x, y, w, 34)
		draw_rect(Rect2(cap.position + Vector2(0, 3), cap.size), Ink.FRAME)
		Ink.frame(self, cap, Color("5e4423"), Color("e2d2ad"))
		Ink.text(self, _ui_scale, str(keys[index]), Vector2(cap.position.x, y + 1), Ink.BODY, Ink.INK, false, 1, w)
		x += w + 4
	var label := Ink.fitting(self, _ui_scale, [action], right - x - 10)
	var action_w := Ink.width(self, _ui_scale, label, Ink.BODY)
	Ink.text(self, _ui_scale, label, Vector2(right - action_w, y + 1), Ink.BODY)
	Ink._dots(self, x + 10, right - action_w - 12, y + 24)

# ---------------------------------------------------------------- XI · Sair

const EXIT_RESUME := Rect2(RIGHT_X, 300, COLUMN, 68)
const EXIT_QUIT := Rect2(RIGHT_X, 390, COLUMN, 68)

func _exit_page() -> void:
	_entry_focus = _ink_button("NotebookResume", EXIT_RESUME, func(): hud.show_overlay(""))
	_ink_button("NotebookQuit", EXIT_QUIT, func():
		if game.has_method("quit_without_save"): game.quit_without_save()
		else: game.save_and_quit())

func _draw_exit() -> void:
	var right := LEFT_X + COLUMN
	Ink.page_title(self, _ui_scale, "SAIR", "O último repouso permanece.", Vector2(LEFT_X, 80), right)
	Ink.heading(self, _ui_scale, "Antes de partir", Vector2(LEFT_X, 228), right, Ink.INK)
	var y := 280.0
	y += Ink.paragraph(self, _ui_scale, "Senu só guarda a jornada ao meditar em uma torre de salvamento.", Vector2(LEFT_X, y), COLUMN, Ink.BODY, Ink.INK, 42)
	y += 24.0
	Ink.paragraph(self, _ui_scale, "Ao sair, o que mudou desde a última torre não será mantido na próxima partida.", Vector2(LEFT_X, y), COLUMN, Ink.BODY, Ink.NOTE, 42)
	var r_right := RIGHT_X + COLUMN
	Ink.heading(self, _ui_scale, "Encerrar a travessia", Vector2(RIGHT_X, TOP), r_right)
	Ink.paragraph(self, _ui_scale, "Você pode continuar explorando e procurar uma torre antes de encerrar.", Vector2(RIGHT_X, 136), COLUMN, Ink.BODY, Ink.INK, 42)
	var resume := EXIT_RESUME
	var hot_resume := _hot("NotebookResume")
	draw_rect(Rect2(resume.position + Vector2(0, 4), resume.size), Color("3f1b10"))
	Ink.frame(self, resume, Color("c49a5c") if hot_resume else Color("3f1b10"), Color("86412b") if hot_resume else Ink.SEAL)
	Ink.text(self, _ui_scale, "Continuar jornada", Vector2(resume.position.x, resume.position.y + 18), Ink.BODY, Ink.SEAL_LIGHT, false, 1, resume.size.x)
	var quit := EXIT_QUIT
	var hot_quit := _hot("NotebookQuit")
	Ink.frame(self, quit, Color("5e4423") if hot_quit else Ink.FRAME, Color(.48, .32, .13, .22) if hot_quit else Color(.36, .25, .12, .09))
	Ink.text(self, _ui_scale, "Sair do jogo", Vector2(quit.position.x, quit.position.y + 18), Ink.BODY, Ink.INK, false, 1, quit.size.x)

# ---------------------------------------------------------------- ajudantes das páginas antigas (Missões, Mapa, Inventário)

func _heading(title: String, subtitle: String) -> void:
	_label(self, title, Rect2(155, 82, 292, 57), 25, INK)
	_label(self, subtitle, Rect2(155, 140, 292, 31), 11, FADED)

func _icon(path: String, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.position = rect.position * _ui_scale
	image.size = rect.size * _ui_scale
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path): image.texture = load(path) as Texture2D
	add_child(image)
	return image

func _label(parent: Node, text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = rect.position * _ui_scale
	label.size = rect.size * _ui_scale
	label.set_meta("notebook_text_box", rect)
	_theme_label(label, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.text = text
	parent.add_child(label)
	return label

func _flow_label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	_theme_label(label, font_size, color)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _theme_label(label: Label, font_size: int, color: Color) -> void:
	label.add_theme_font_override("font", _serif)
	label.add_theme_font_size_override("font_size", roundi(font_size * _ui_scale))
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", roundi(2 * _ui_scale))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _button(parent: Node, text: String, rect: Rect2, callback: Callable) -> Button:
	var button := Button.new()
	button.position = rect.position * _ui_scale
	button.size = rect.size * _ui_scale
	button.text = text
	button.add_theme_font_override("font", _serif)
	button.add_theme_font_size_override("font_size", roundi(15 * _ui_scale))
	Style.skin_button(button, "ink")
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	return button

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	return style

func _theme_scroll(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 5 * _ui_scale
	bar.add_theme_stylebox_override("scroll", _style(Color(.3, .2, .1, .02), Color(0, 0, 0, 0)))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, _style(Color(.36, .27, .14, .28), Color(0, 0, 0, 0)))

