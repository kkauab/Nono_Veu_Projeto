extends Control
## Menu da torre (fase 2, 15/12/2026; prévia aprovada em tmp/fase2_torre/previa_menu_torre_v3.png).
##
## Senu medita com a mão no totem; o painel escuro à esquerda fica transparente para a direita
## e o mundo continua visível. Opções: Árvore das Emanações, Forja, Banho de Maria, Inscrição, Viajar e Levantar.
## Forja e Banho abrem uma confirmação no próprio painel. Teclado (W/S, E, Esc) e clique.
## Regras em scripts/progression/tower_services.gd; a cena (gravar, levantar) em port_demo.gd.

const Tower = preload("res://scripts/progression/tower_services.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
## Fase 3: a Forja também eleva a arma de estágio quando o domínio está pleno.
const Families = preload("res://scripts/progression/weapon_families.gd")
## Fase 4: o menu Inscrição grava um glifo (tipo de dano) numa arma.
const Inscriptions = preload("res://scripts/progression/weapon_inscriptions.gd")
## Viajar (28/12/2026): lista das torres conhecidas, com o rolo do mapa ao lado.
const Travel = preload("res://scripts/world/tower_travel.gd")
const TravelMap = preload("res://scripts/ui/tower_travel_map.gd")
const DayNight = preload("res://scripts/world/day_night.gd")
const WaitScene = preload("res://scripts/ui/tower_wait_scene.gd")
const WAITS := [["amanhecer", "Até o amanhecer"], ["anoitecer", "Até o anoitecer"]]
const TAB_ICONS := {"viajar": "caderno/aba_mapa", "torre": "caderno/aba_senu"}
const ICON_DIR := "res://assets/ui/icones_v1/torre/"
const INK := Color("09181e")
const GOLD := Color("cfac70")
const IVORY := Color("f1e8d3")
const MUTED := Color("a3b6ad")
const WARN := Color("d9ad8a")
const GOOD := Color("9fd8c4")
const FIRST_ROW := 144.0
const ROW_STEP := 49.0
const ROW_HEIGHT := 40.0
const TEXT_X := 92.0
const MAIN := [
	["arvore", "Árvore das Emanações"],
	["forja", "Forja"],
	["banho", "Banho de Maria"],
	["inscricao", "Inscrição"],
	["viajar", "Viajar"],
	["esperar", "Esperar"],
	["levantar", "Levantar"],
]

var hud: Control
var game: Node
## "esperar" (28/12/2026) adianta o relógio do Porto até o amanhecer ou o anoitecer.
## "menu", "forja", "banho", "inscricao" (escolher a arma) "glifos" (escolher o glifo) ou "viajar".
var mode := "menu"
## Arma escolhida no menu Inscrição, cujos glifos o modo "glifos" lista.
var glyph_weapon := ""
var selected := 0
var notice := ""
var notice_color := GOLD
var _notice_time := 0.0
var _icons: Dictionary = {}
var _buttons: Array[Button] = []
var _clock := 0.0
var _map: Control
## Senu já está de partida: o menu some e não responde mais.
var departing := false
## A animação do tempo passando, enquanto dura: o menu some e volta depois.
var waiting: Control

func configure(owner_hud: Control, world: Node) -> void:
	hud = owner_hud
	game = world
	name = "TowerPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for id in ["arvore", "forja", "banho", "inscricao", "esperar", "levantar"]:
		var path: String = ICON_DIR + "torre_" + id + ".png"
		_icons[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_rebuild()

## Linhas da tela atual: [id, texto, detalhe à direita, habilitada].
func rows() -> Array:
	var data: Dictionary = game.store.data
	match mode:
		"viajar":
			var towers := []
			for tower in Travel.destinations(game): towers.append(["torre:" + tower, Tower.tower_name(tower), "", true])
			towers.append(["voltar", "Voltar", "", true])
			return towers
		"esperar":
			var waits := []
			for wait: Array in WAITS:
				waits.append(["esperar:" + wait[0], wait[1], _wait_rest() if game.day_night.waits_left() <= 0 else "%dh" % int(DayNight.wait_hour(wait[0])), game.day_night.waits_left() > 0])
			waits.append(["voltar", "Voltar", "", true])
			return waits
		"forja":
			var list := []
			for id in WeaponCatalog.IDS:
				if not WeaponCatalog.owns(data, id): continue
				var definition := Tower.weapon(id)
				var level := Tower.forge_level(data, id)
				var cost := Tower.forge_cost(data, id)
				var detail := "máximo" if cost < 0 else "%d óbolos" % cost
				list.append(["arma:" + id, "%s  +%d" % [Families.display_name(data, definition), level], detail, Tower.forge_blocker(data, id) == ""])
				# A elevação só aparece com o domínio pleno; o progresso fica na ficha do Senu.
				if Families.full(data, id):
					var next_name := str(Families.stage_def(id, Families.stage(data, id) + 1)["name"])
					list.append(["elevar:" + id, "Elevar: %s" % next_name, "estágio " + Families.roman(Families.stage(data, id) + 1), Families.ascend_blocker(data, id) == ""])
			list.append(["voltar", "Voltar", "", true])
			return list
		"inscricao":
			var weapons := []
			for id in WeaponCatalog.IDS:
				if not WeaponCatalog.owns(data, id): continue
				var glyph := Inscriptions.inscription(data, id)
				weapons.append(["inscrever:" + id, Families.display_name(data, Tower.weapon(id)), Inscriptions.glyph_name(glyph) if glyph != "" else "sem glifo", true])
			weapons.append(["voltar", "Voltar", "", true])
			return weapons
		"glifos":
			var glyphs := []
			for glyph in Inscriptions.ORDER:
				var detail := "não aprendido"
				if Inscriptions.inscription(data, glyph_weapon) == glyph: detail = "gravado"
				elif Inscriptions.known(data, glyph): detail = "%d óbolos" % Inscriptions.INSCRIBE_COST
				glyphs.append(["glifo:" + glyph, Inscriptions.glyph_name(glyph), detail, Inscriptions.inscribe_blocker(data, glyph_weapon, glyph) == ""])
			glyphs.append(["voltar", "Voltar", "", true])
			return glyphs
		"banho":
			return [["banhar", "Banhar-se", "%d óbolos" % Tower.bath_cost(data), Tower.bath_blocker(data) == ""], ["voltar", "Voltar", "", true]]
	var main := []
	for entry in MAIN:
		if entry[0] == "esperar" and game.get("day_night") == null: continue
		main.append([entry[0], entry[1], "", entry[0] != "viajar" or not Travel.destinations(game).is_empty()])
	return main

func description() -> String:
	var data: Dictionary = game.store.data
	var current: Array = rows()[selected]
	var id: String = current[0]
	match id:
		"arvore":
			var free := int(data["fragments"])
			return "%d Nous para aprender" % free if free > 0 else "Reveja as emanações · nenhum Nous livre"
		"forja":
			return "Têmpera da arma (+10% do dano base por nível, até +4) e elevação do domínio."
		"banho":
			var spent := Tower.spent_nous(data)
			if spent <= 0: return "Nenhuma emanação aprendida para dissolver."
			return "Dissolve as emanações e devolve %d Nous · %d óbolos" % [spent, Tower.bath_cost(data)]
		"inscricao":
			return "Grave um glifo numa arma: fogo, água, mente ou sombra mudam o dano contra cada inimigo."
		"viajar":
			if Travel.destinations(game).is_empty(): return "Medite em outra torre para abrir o caminho até ela."
			return "Siga até outra torre em que Senu já meditou."
		"esperar":
			return "Agora é dia %d, %s. %s" % [game.day_night.day, game.day_night.clock_text(), _waits_text()]
		"levantar":
			return "Erguer-se e seguir viagem" + (" · grava as mudanças" if game.has_unsaved_progress() else "")
		"banhar":
			var reason := Tower.bath_blocker(data)
			if reason != "": return reason
			return "Devolve %d Nous de %d emanações. O próximo banho custará %d óbolos." % [Tower.spent_nous(data), data["skills"].size(), mini(Tower.BATH_MAX, Tower.BATH_BASE * (int(data.get("respecs", 0)) + 2))]
		"voltar":
			return "Voltar à escolha da arma" if mode == "glifos" else "Voltar às opções da torre"
	if id.begins_with("esperar:") and game.day_night.waits_left() <= 0:
		return _waits_text()
	if id == "esperar:amanhecer":
		return "As lojas abrem as portas e as barracas voltam à rua."
	if id == "esperar:anoitecer":
		return "O Porto escurece; lojas e barracas fecham até de manhã."
	if id.begins_with("torre:"):
		return "%s · ao chegar, a memória é ancorada e os inimigos se renovam." % Travel.place_name(id.trim_prefix("torre:"))
	if id.begins_with("inscrever:"):
		var engraved := Inscriptions.inscription(data, id.trim_prefix("inscrever:"))
		return Inscriptions.describe(engraved) if engraved == "" else "%s · %s" % [Inscriptions.glyph_name(engraved), Inscriptions.describe(engraved)]
	if id.begins_with("glifo:"):
		var glyph := id.trim_prefix("glifo:")
		if not Inscriptions.known(data, glyph): return "Ainda não aprendido. " + str(Inscriptions.GLYPHS[glyph]["source"])
		var refusal := Inscriptions.inscribe_blocker(data, glyph_weapon, glyph)
		return Inscriptions.describe(glyph) if refusal == "" else "%s · %s" % [refusal, Inscriptions.describe(glyph)]
	if id.begins_with("elevar:"):
		var family_id := id.trim_prefix("elevar:")
		var blocked := Families.ascend_blocker(data, family_id)
		if blocked != "": return blocked
		var next: Dictionary = Families.stage_def(family_id, Families.stage(data, family_id) + 1)
		var gains: Array[String] = ["+%d de dano" % roundi(float(next.get("damage", 0)))]
		for key in ["technique", "power"]:
			if next.has(key) and not str(next[key]) in str(Families.stage_def(family_id, Families.stage(data, family_id)).get(key, "")): gains.append(str(next[key]))
		return "Estágio %s · %s" % [Families.roman(Families.stage(data, family_id) + 1), " · ".join(gains)]
	if id.begins_with("arma:"):
		var weapon_id := id.trim_prefix("arma:")
		var reason := Tower.forge_blocker(data, weapon_id)
		if reason != "": return reason
		var definition := Tower.weapon(weapon_id)
		var next := roundi(float(definition.damage) * Tower.FORGE_STEP * (Tower.forge_level(data, weapon_id) + 1))
		return "Dano %d → %d (+%d no total da têmpera)" % [definition.damage + Tower.forge_bonus(data, weapon_id), definition.damage + next, next]
	return ""

func title() -> String:
	return {"forja": "Forja", "banho": "Banho de Maria", "inscricao": "Inscrição", "glifos": "Inscrição", "viajar": "Viajar", "esperar": "Esperar"}.get(mode, Tower.tower_name(str(game.tower_item.item_id) if is_instance_valid(game.get("tower_item")) else ""))

func move(step: int) -> void:
	var count := rows().size()
	selected = posmod(selected + step, count)
	queue_redraw()

func choose() -> void:
	var current: Array = rows()[selected]
	var id: String = current[0]
	if departing or waiting != null: return
	if not bool(current[3]) and id == "viajar": return
	match id:
		"arvore":
			hud.show_overlay("tree")
			return
		"forja", "banho", "inscricao", "viajar", "esperar":
			mode = id
			selected = 0
			_rebuild()
			return
		"levantar":
			hud.show_overlay("")
			return
		"voltar":
			back()
			return
		"banhar":
			var refund: int = game.tower_bath()
			if refund >= 0:
				_say("O banho dissolve as emanações · +%d Nous" % refund, GOOD)
				_back_to_menu(2)
			else:
				_say(Tower.bath_blocker(game.store.data), WARN)
			return
	if id.begins_with("esperar:"):
		_wait(id.trim_prefix("esperar:"))
		return
	if id.begins_with("torre:"):
		departing = game.tower_travel(id.trim_prefix("torre:"))
		return
	if id.begins_with("inscrever:"):
		glyph_weapon = id.trim_prefix("inscrever:")
		mode = "glifos"
		selected = 0
		_rebuild()
		return
	if id.begins_with("glifo:"):
		var glyph := id.trim_prefix("glifo:")
		if game.tower_inscribe(glyph_weapon, glyph):
			_say("%s gravado · %s" % [Inscriptions.glyph_name(glyph), Families.display_name(game.store.data, Tower.weapon(glyph_weapon))], GOOD)
		else:
			_say(Inscriptions.inscribe_blocker(game.store.data, glyph_weapon, glyph), WARN)
		_rebuild()
		return
	if id.begins_with("elevar:"):
		var family_id := id.trim_prefix("elevar:")
		if game.tower_ascend(family_id):
			_say("%s · estágio %s" % [Families.display_name(game.store.data, Tower.weapon(family_id)), Families.roman(Families.stage(game.store.data, family_id))], GOOD)
		else:
			_say(Families.ascend_blocker(game.store.data, family_id), WARN)
		_rebuild()
		return
	if id.begins_with("arma:"):
		var weapon_id := id.trim_prefix("arma:")
		if game.tower_forge(weapon_id):
			_say("%s temperada · +%d" % [Families.display_name(game.store.data, Tower.weapon(weapon_id)), Tower.forge_level(game.store.data, weapon_id)], GOOD)
		else:
			_say(Tower.forge_blocker(game.store.data, weapon_id), WARN)
		_rebuild()

func _wait_rest() -> String:
	return "em %d min" % game.day_night.wait_minutes()

func _waits_text() -> String:
	match game.day_night.waits_left():
		0: return "A pedra descansa: você já esperou duas vezes. Volte em %d min." % game.day_night.wait_minutes()
		1: return "Resta 1 espera; depois a pedra descansa por 1 hora."
	return "Duas esperas; depois a pedra descansa por 1 hora."

## O menu some, o sol e a lua cruzam o céu (tower_wait_scene.gd) e Senu volta às opções da torre.
func _wait(id: String) -> void:
	if game.day_night.waits_left() <= 0:
		_say(_waits_text(), WARN)
		return
	waiting = WaitScene.new()
	waiting.begin(hud, game.day_night, DayNight.wait_hour(id))
	waiting.finished.connect(_waited.bind(id))
	add_child(waiting)

func _waited(id: String) -> void:
	waiting = null
	if not game.tower_wait(id) or not is_inside_tree(): return
	_say("Dia %d · %s" % [game.day_night.day, "o sol volta ao Porto" if id == "amanhecer" else "a noite cobre o Porto"], GOOD)
	_back_to_menu(_menu_index("levantar"))

func back() -> void:
	if departing or waiting != null: return
	if mode == "glifos":
		# Volta à lista de armas, com a arma de antes marcada.
		mode = "inscricao"
		selected = maxi(0, rows().map(func(row): return row[0]).find("inscrever:" + glyph_weapon))
		_rebuild()
	elif mode != "menu":
		_back_to_menu(_menu_index(mode))
	else:
		hud.show_overlay("")

## Posição de uma opção no menu principal (para voltar com ela marcada).
func _menu_index(id: String) -> int:
	for index in range(MAIN.size()):
		if MAIN[index][0] == id: return index
	return 0

func _back_to_menu(index: int) -> void:
	mode = "menu"
	selected = index
	_rebuild()

func _say(text: String, color: Color) -> void:
	notice = text
	notice_color = color
	_notice_time = 3.0
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo and not (event.is_action("move_up") or event.is_action("move_down")): return
	if event.is_action_pressed("pause_game") or event.is_action_pressed("ui_cancel"):
		back()
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		move(-1)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		move(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		choose()
	else:
		return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_clock += delta
	_notice_time = maxf(0.0, _notice_time - delta)
	if departing: modulate.a = maxf(0.0, modulate.a - delta * 4.0)
	# Só o desenho do menu some; a cena do tempo é filha dele e continua à vista.
	var hiding: bool = waiting != null and waiting._phase != "out"
	self_modulate.a = move_toward(self_modulate.a, 0.0 if hiding else 1.0, delta * 3.0)
	if hud != null and hud.size != size: _place_buttons()
	queue_redraw()

# ---------------------------------------------------------------- botões (clique)

func _rebuild() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	var list := rows()
	selected = clampi(selected, 0, list.size() - 1)
	_show_map(mode == "viajar")
	for index in range(list.size()):
		var button := Button.new()
		button.name = "Opcao_" + str(list[index][0]).replace(":", "_")
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		for style in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		var row := index
		button.mouse_entered.connect(func() -> void:
			selected = row
			queue_redraw())
		button.pressed.connect(func() -> void:
			selected = row
			choose())
		add_child(button)
		_buttons.append(button)
	_place_buttons()
	queue_redraw()

func _place_buttons() -> void:
	if hud == null: return
	var factor: float = hud._factor
	var offset: Vector2 = hud._offset
	for index in range(_buttons.size()):
		var rect := _row(index, _buttons.size())
		_buttons[index].position = offset + rect.position * factor
		_buttons[index].size = rect.size * factor

## Até 5 linhas cabem no passo normal; com mais (Forja com elevações), o passo encolhe.
static func row_step(count: int) -> float:
	return minf(ROW_STEP, 5.6 * ROW_STEP / maxf(1.0, float(count)))

static func row_rect(index: int, count: int = 0) -> Rect2:
	return Rect2(30, FIRST_ROW + index * row_step(count), 390, minf(ROW_HEIGHT, row_step(count) - 2.0) if count > 0 else ROW_HEIGHT)

## Na viagem a lista cresce com as torres: as linhas usam também o espaço do saldo e encolhem sem se cobrir.
func _row(index: int, count: int) -> Rect2:
	if mode != "viajar": return row_rect(index, count)
	var step := _step(count)
	return Rect2(30, FIRST_ROW + index * step, 390, minf(ROW_HEIGHT, step - 3.0))

func _step(count: int) -> float:
	return minf(ROW_STEP, 288.0 / maxf(1.0, float(count))) if mode == "viajar" else row_step(count)

## O rolo do mapa do Senu, à direita, aponta a torre marcada na lista.
func _show_map(shown: bool) -> void:
	if not shown:
		if _map != null: _map.queue_free()
		_map = null
	elif _map == null:
		_map = TravelMap.new()
		add_child(_map)
		_map.configure(self)

## Torre marcada na lista da viagem, ou "".
func chosen_tower() -> String:
	if mode != "viajar": return ""
	var id: String = rows()[selected][0]
	return id.trim_prefix("torre:") if id.begins_with("torre:") else ""

var _v1_icons := {}

func _v1_icon(file: String) -> Texture2D:
	if file == "": return null
	if not _v1_icons.has(file):
		var path := "res://assets/ui/icones_v1/" + file + ".png"
		_v1_icons[file] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _v1_icons[file]

# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if hud == null or game == null: return
	var factor: float = hud._factor
	var offset: Vector2 = hud._offset
	var view := get_viewport_rect().size
	# Painel escuro à esquerda, transparente para a direita (em tela cheia, sem barras).
	var strips := 90
	for index in range(strips):
		var x := float(index) / strips
		var alpha := .9 if x < .38 else .9 * pow(maxf(0.0, 1.0 - (x - .38) / .62), 1.7)
		draw_rect(Rect2(Vector2(x * view.x * .62, 0), Vector2(view.x * .62 / strips + 1, view.y)), Color(INK, alpha))
	draw_set_transform(offset, 0, Vector2.ONE * factor)
	_draw_title()
	var list := rows()
	for index in range(list.size()):
		_draw_row(index, list[index])
	var bottom := FIRST_ROW + list.size() * _step(list.size())
	var text := notice if _notice_time > 0.0 else description()
	var color := notice_color if _notice_time > 0.0 else Color(IVORY, .82)
	_text(text, Vector2(TEXT_X, bottom + 26), 14, color, false, 330)
	if mode != "viajar": _draw_balance(Vector2(TEXT_X, bottom + 74))
	_draw_keys(Vector2(TEXT_X, 510))
	draw_set_transform(Vector2.ZERO)

func _draw_title() -> void:
	# Faixa do título: um pouco mais clara, com filete de bronze que some para a direita.
	for index in range(40):
		var x := 22.0 + index * 12.0
		draw_rect(Rect2(x, 27, 12, 54), Color(.22, .28, .26, .28 * (1.0 - index / 40.0)))
	_fade_line(Vector2(22, 81), 480, GOLD, .7)
	var frame := Rect2(30, 33, 42, 42)
	draw_rect(frame, Color(INK, .9))
	draw_rect(frame, Color(GOLD, .75), false, 1.0)
	var sun: Texture2D = hud.get("_hud_icons").get("sol")
	if sun != null:
		_pixel(sun, frame.get_center(), 38)
	_text(title(), Vector2(TEXT_X, 64), 24, IVORY, true)
	var subtitle: String = {"menu": "Memória ancorada · vida restaurada", "forja": "Temperar uma arma encontrada", "banho": "Dissolver as emanações aprendidas",
		"inscricao": "Gravar um glifo numa arma encontrada", "viajar": "Torres em que Senu já meditou", "esperar": ["A pedra descansa", "Resta 1 espera; depois, só em 1 hora", "Restam 2 esperas; depois, só em 1 hora"][game.day_night.waits_left()] if game.get("day_night") != null else ""}.get(mode, "Glifo para " + Families.display_name(game.store.data, Tower.weapon(glyph_weapon)) if Tower.weapon(glyph_weapon) != null else "")
	_text(subtitle, Vector2(TEXT_X, 122), 14, MUTED)

func _draw_row(index: int, row: Array) -> void:
	var rect := _row(index, rows().size())
	var chosen := index == selected
	var enabled: bool = row[3]
	if chosen:
		# Faixa dourada em gradiente e uma setinha.
		for step in range(32):
			var x := rect.position.x - 8 + step * 13.0
			draw_rect(Rect2(x, rect.position.y, 13, rect.size.y), Color(GOLD, .30 * pow(1.0 - step / 32.0, 1.2)))
		var tip := Vector2(rect.position.x + 14, rect.get_center().y)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-3, -4), tip + Vector2(2, 0), tip + Vector2(-3, 4)]), GOLD)
	var id: String = row[0]
	var icon_id := id if _icons.has(id) else ("forja" if id.begins_with("arma:") else ("banho" if id == "banhar" else ("levantar" if id == "voltar" else "")))
	var center := Vector2(66, rect.get_center().y)
	if id.begins_with("glifo:"):
		# Glifos: 16 px como os ícones da torre (x2, nítidos).
		var glyph_icon := _v1_icon(Inscriptions.icon_file(id.trim_prefix("glifo:")))
		if glyph_icon != null: _pixel(glyph_icon, center, 0.0, Color.WHITE if Inscriptions.known(game.store.data, id.trim_prefix("glifo:")) else Color(.45, .45, .45))
	elif id.begins_with("arma:") or id.begins_with("elevar:") or id.begins_with("inscrever:"):
		var weapon_id := id.get_slice(":", 1)
		var definition := Tower.weapon(weapon_id)
		# Ícone do estágio da arma; na elevação, o do estágio seguinte.
		var stage_index := Families.stage(game.store.data, weapon_id) + (1 if id.begins_with("elevar:") else 0)
		var weapon_icon: Texture2D = _v1_icon(Families.icon_file_at(weapon_id, stage_index, 48))
		if weapon_icon == null and definition != null: weapon_icon = hud.get("_weapon_icons").get(definition.category)
		if weapon_icon != null: _pixel(weapon_icon, center, 26, Color.WHITE if enabled else Color(.6, .6, .6))
	elif TAB_ICONS.has(id.get_slice(":", 0)):
		# Fitas do caderno (24 px): o mapa e o ankh.
		var tab := _v1_icon(TAB_ICONS[id.get_slice(":", 0)])
		if tab != null: _pixel(tab, center, 28 if id == "viajar" else 20, Color.WHITE if enabled else Color(.6, .6, .6))
	elif _icons.get(icon_id) != null:
		# Ícones da torre: 16 px sempre ×2 em relação ao HUD (inteiro, nearest).
		_pixel(_icons[icon_id], center, 0.0, Color.WHITE if enabled else Color(.6, .6, .6))
	var color := IVORY if enabled else Color(MUTED, .8)
	_text(str(row[1]), Vector2(TEXT_X, rect.position.y + 7 + rect.size.y * .5), 20, color, true)
	if str(row[2]) != "":
		var detail := str(row[2])
		var width: float = _tw(detail, 14)
		_text(detail, Vector2(rect.end.x - 18 - width, rect.position.y + 25), 14, GOLD if enabled else WARN)
	_fade_line(Vector2(52, rect.end.y + 4), 300, GOLD, .45)

func _draw_balance(at: Vector2) -> void:
	var data: Dictionary = game.store.data
	var icons: Dictionary = hud.get("_hud_icons")
	var x := at.x
	if icons.get("obolo") != null: _pixel(icons["obolo"], Vector2(x + 5, at.y - 4), 11)
	var coins := "%d óbolos" % Economy.coins(data)
	_text(coins, Vector2(x + 16, at.y), 14, IVORY)
	x += 16 + _tw(coins, 14) + 28
	if icons.get("nous") != null: _pixel(icons["nous"], Vector2(x + 4, at.y - 4), 12)
	_text("%d Nous" % int(data["fragments"]), Vector2(x + 16, at.y), 14, IVORY)

func _draw_keys(at: Vector2) -> void:
	var x := at.x
	for pair in [["[E]", "Escolher"], ["[Esc]", "Levantar" if mode == "menu" else "Voltar"], ["[W/S]", "Mover"]]:
		_text(pair[0], Vector2(x, at.y), 14, GOLD)
		x += _tw(pair[0], 14) + 6
		_text(pair[1], Vector2(x, at.y), 14, IVORY)
		x += _tw(pair[1], 14) + 22

## Filete de bronze que some para a direita.
func _fade_line(from: Vector2, length: float, color: Color, strength: float) -> void:
	var steps := 24
	for index in range(steps):
		var a := from + Vector2(length * index / steps, 0)
		draw_line(a, a + Vector2(length / steps, 0), Color(color, strength * (1.0 - float(index) / steps)), 1.0)

# Nitidez (16/12/2026): texto e ícones em pixels da janela, como na tela da Árvore
# (emanations_screen.gd): posição inteira e sem sobreamostragem.
const Typography = preload("res://scripts/ui/ui_typography.gd")

func _font_for(serif: bool) -> Font:
	return Typography.crisp(serif)

func _window_scale() -> float:
	if not is_inside_tree(): return 1.0
	return maxf(.01, get_viewport().get_final_transform().get_scale().x)

func _text_px(point_size: int) -> int:
	return maxi(1, roundi(point_size * hud._factor * _window_scale()))

## Largura em unidades do HUD (960 × 540), medida no tamanho real da janela.
func _tw(text: String, point_size: int, serif := false) -> float:
	return _font_for(serif).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_px(point_size)).x / (hud._factor * _window_scale())

func _text(text: String, position: Vector2, point_size: int, color: Color, serif := false, width := -1.0) -> void:
	var lines: Array = [text]
	if width > 0.0:
		lines = []
		var line := ""
		for word in text.split(" ", false):
			var proposed: String = word if line.is_empty() else line + " " + word
			if not line.is_empty() and _tw(proposed, point_size, serif) > width:
				lines.append(line)
				line = word
			else:
				line = proposed
		lines.append(line)
	var s := _window_scale()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / s)
	for row in range(lines.size()):
		var at: Vector2 = position + Vector2(0, row * (point_size + 5))
		var pixel: Vector2 = ((hud._offset + at * hud._factor) * s).round()
		draw_string(_font_for(serif), pixel, str(lines[row]), HORIZONTAL_ALIGNMENT_LEFT, -1, _text_px(point_size), color)
	draw_set_transform(hud._offset, 0, Vector2.ONE * hud._factor)

## Ícone em pixels de tela e escala inteira (nearest), centrado num ponto do HUD.
func _pixel(texture: Texture2D, center: Vector2, room: float, tint: Color = Color.WHITE) -> void:
	var factor: float = hud._factor
	var offset: Vector2 = hud._offset
	var s := _window_scale()
	var native := texture.get_size()
	var whole := maxf(1.0, roundf(room * factor * s / maxf(native.x, native.y))) if room > 0.0 else 2.0 * maxf(1.0, floorf(factor * s + .001))
	var box := native * whole
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / s)
	draw_texture_rect(texture, Rect2(((offset + center * factor) * s - box * .5).round(), box), false, tint)
	draw_set_transform(offset, 0, Vector2.ONE * factor)
