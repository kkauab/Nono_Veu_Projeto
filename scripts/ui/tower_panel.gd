extends Control
## Menu da torre (fase 2, 15/12/2026; prévia aprovada em tmp/fase2_torre/previa_menu_torre_v3.png).
##
## Senu medita com a mão no totem; o painel escuro à esquerda fica transparente para a direita
## e o mundo continua visível. Opções: Árvore das Emanações, Forja, Banho de Maria e Levantar.
## Forja e Banho abrem uma confirmação no próprio painel. Teclado (W/S, E, Esc) e clique.
## Regras em scripts/progression/tower_services.gd; a cena (gravar, levantar) em port_demo.gd.

const Tower = preload("res://scripts/progression/tower_services.gd")
const Economy = preload("res://scripts/economy/economy.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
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
	["levantar", "Levantar"],
]

var hud: Control
var game: Node
## "menu", "forja" ou "banho".
var mode := "menu"
var selected := 0
var notice := ""
var notice_color := GOLD
var _notice_time := 0.0
var _icons: Dictionary = {}
var _buttons: Array[Button] = []
var _clock := 0.0

func configure(owner_hud: Control, world: Node) -> void:
	hud = owner_hud
	game = world
	name = "TowerPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for id in ["arvore", "forja", "banho", "levantar"]:
		var path: String = ICON_DIR + "torre_" + id + ".png"
		_icons[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_rebuild()

## Linhas da tela atual: [id, texto, detalhe à direita, habilitada].
func rows() -> Array:
	var data: Dictionary = game.store.data
	match mode:
		"forja":
			var list := []
			for id in WeaponCatalog.IDS:
				if not WeaponCatalog.owns(data, id): continue
				var definition := Tower.weapon(id)
				var level := Tower.forge_level(data, id)
				var cost := Tower.forge_cost(data, id)
				var detail := "máximo" if cost < 0 else "%d óbolos" % cost
				list.append(["arma:" + id, "%s  +%d" % [definition.display_name, level], detail, Tower.forge_blocker(data, id) == ""])
			list.append(["voltar", "Voltar", "", true])
			return list
		"banho":
			return [["banhar", "Banhar-se", "%d óbolos" % Tower.bath_cost(data), Tower.bath_blocker(data) == ""], ["voltar", "Voltar", "", true]]
	var main := []
	for entry in MAIN:
		main.append([entry[0], entry[1], "", true])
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
			return "Têmpera da arma: +10% do dano base por nível, até +4."
		"banho":
			var spent := Tower.spent_nous(data)
			if spent <= 0: return "Nenhuma emanação aprendida para dissolver."
			return "Dissolve as emanações e devolve %d Nous · %d óbolos" % [spent, Tower.bath_cost(data)]
		"levantar":
			return "Erguer-se e seguir viagem" + (" · grava as mudanças" if game.has_unsaved_progress() else "")
		"banhar":
			var reason := Tower.bath_blocker(data)
			if reason != "": return reason
			return "Devolve %d Nous de %d emanações. O próximo banho custará %d óbolos." % [Tower.spent_nous(data), data["skills"].size(), mini(Tower.BATH_MAX, Tower.BATH_BASE * (int(data.get("respecs", 0)) + 2))]
		"voltar":
			return "Voltar às opções da torre"
	if id.begins_with("arma:"):
		var weapon_id := id.trim_prefix("arma:")
		var reason := Tower.forge_blocker(data, weapon_id)
		if reason != "": return reason
		var definition := Tower.weapon(weapon_id)
		var next := roundi(float(definition.damage) * Tower.FORGE_STEP * (Tower.forge_level(data, weapon_id) + 1))
		return "Dano %d → %d (+%d no total da têmpera)" % [definition.damage + Tower.forge_bonus(data, weapon_id), definition.damage + next, next]
	return ""

func title() -> String:
	return {"forja": "Forja", "banho": "Banho de Maria"}.get(mode, Tower.tower_name(str(game.tower_item.item_id) if is_instance_valid(game.get("tower_item")) else ""))

func move(step: int) -> void:
	var count := rows().size()
	selected = posmod(selected + step, count)
	queue_redraw()

func choose() -> void:
	var current: Array = rows()[selected]
	var id: String = current[0]
	match id:
		"arvore":
			hud.show_overlay("tree")
			return
		"forja", "banho":
			mode = id
			selected = 0
			_rebuild()
			return
		"levantar":
			hud.show_overlay("")
			return
		"voltar":
			_back_to_menu(1 if mode == "forja" else 2)
			return
		"banhar":
			var refund: int = game.tower_bath()
			if refund >= 0:
				_say("O banho dissolve as emanações · +%d Nous" % refund, GOOD)
				_back_to_menu(2)
			else:
				_say(Tower.bath_blocker(game.store.data), WARN)
			return
	if id.begins_with("arma:"):
		var weapon_id := id.trim_prefix("arma:")
		if game.tower_forge(weapon_id):
			_say("%s temperada · +%d" % [Tower.weapon(weapon_id).display_name, Tower.forge_level(game.store.data, weapon_id)], GOOD)
		else:
			_say(Tower.forge_blocker(game.store.data, weapon_id), WARN)
		_rebuild()

func back() -> void:
	if mode != "menu":
		_back_to_menu(1 if mode == "forja" else 2)
	else:
		hud.show_overlay("")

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
	if hud != null and hud.size != size: _place_buttons()
	queue_redraw()

# ---------------------------------------------------------------- botões (clique)

func _rebuild() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	var list := rows()
	selected = clampi(selected, 0, list.size() - 1)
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
		var rect := row_rect(index)
		_buttons[index].position = offset + rect.position * factor
		_buttons[index].size = rect.size * factor

static func row_rect(index: int) -> Rect2:
	return Rect2(30, FIRST_ROW + index * ROW_STEP, 390, ROW_HEIGHT)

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
	var bottom := FIRST_ROW + list.size() * ROW_STEP
	var text := notice if _notice_time > 0.0 else description()
	var color := notice_color if _notice_time > 0.0 else Color(IVORY, .82)
	_text(text, Vector2(TEXT_X, bottom + 26), 11, color, false, 330)
	_draw_balance(Vector2(TEXT_X, bottom + 74))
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
	var subtitle := "Memória ancorada · vida restaurada" if mode == "menu" else ("Temperar uma arma encontrada" if mode == "forja" else "Dissolver as emanações aprendidas")
	_text(subtitle, Vector2(TEXT_X, 122), 11, MUTED)

func _draw_row(index: int, row: Array) -> void:
	var rect := row_rect(index)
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
	if id.begins_with("arma:"):
		var definition := Tower.weapon(id.trim_prefix("arma:"))
		var weapon_icon: Texture2D = hud.get("_weapon_icons").get(definition.category) if definition != null else null
		if weapon_icon != null: _pixel(weapon_icon, center, 26, Color.WHITE if enabled else Color(.6, .6, .6))
	elif _icons.get(icon_id) != null:
		# Ícones da torre: 16 px sempre ×2 em relação ao HUD (inteiro, nearest).
		_pixel(_icons[icon_id], center, 0.0, Color.WHITE if enabled else Color(.6, .6, .6))
	var color := IVORY if enabled else Color(MUTED, .8)
	_text(str(row[1]), Vector2(TEXT_X, rect.position.y + 27), 20, color, true)
	if str(row[2]) != "":
		var detail := str(row[2])
		var width: float = hud.font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(detail, Vector2(rect.end.x - 18 - width, rect.position.y + 25), 12, GOLD if enabled else WARN)
	_fade_line(Vector2(52, rect.end.y + 4), 300, GOLD, .45)

func _draw_balance(at: Vector2) -> void:
	var data: Dictionary = game.store.data
	var icons: Dictionary = hud.get("_hud_icons")
	var x := at.x
	if icons.get("obolo") != null: _pixel(icons["obolo"], Vector2(x + 5, at.y - 4), 11)
	var coins := "%d óbolos" % Economy.coins(data)
	_text(coins, Vector2(x + 16, at.y), 11, IVORY)
	x += 16 + hud.font.get_string_size(coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 28
	if icons.get("nous") != null: _pixel(icons["nous"], Vector2(x + 4, at.y - 4), 12)
	_text("%d Nous" % int(data["fragments"]), Vector2(x + 16, at.y), 11, IVORY)

func _draw_keys(at: Vector2) -> void:
	var x := at.x
	for pair in [["[E]", "Escolher"], ["[Esc]", "Levantar" if mode == "menu" else "Voltar"], ["[W/S]", "Mover"]]:
		_text(pair[0], Vector2(x, at.y), 11, GOLD)
		x += hud.font.get_string_size(pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 6
		_text(pair[1], Vector2(x, at.y), 11, IVORY)
		x += hud.font.get_string_size(pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22

## Filete de bronze que some para a direita.
func _fade_line(from: Vector2, length: float, color: Color, strength: float) -> void:
	var steps := 24
	for index in range(steps):
		var a := from + Vector2(length * index / steps, 0)
		draw_line(a, a + Vector2(length / steps, 0), Color(color, strength * (1.0 - float(index) / steps)), 1.0)

func _text(text: String, position: Vector2, point_size: int, color: Color, serif := false, width := -1.0) -> void:
	var chosen: Font = hud.title_font if serif else hud.font
	if width > 0.0:
		var lines: String = hud._wrapped_text(text, width, chosen, point_size)
		var row := 0
		for line in lines.split("\n"):
			draw_string(chosen, position + Vector2(0, row * (point_size + 5)), line, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, color)
			row += 1
		return
	draw_string(chosen, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, color)

## Ícone em pixels de tela e escala inteira (nearest), centrado num ponto do HUD.
func _pixel(texture: Texture2D, center: Vector2, room: float, tint: Color = Color.WHITE) -> void:
	var factor: float = hud._factor
	var offset: Vector2 = hud._offset
	var native := texture.get_size()
	var whole := maxf(1.0, roundf(room * factor / maxf(native.x, native.y))) if room > 0.0 else 2.0 * maxf(1.0, floorf(factor + .001))
	var box := native * whole
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(texture, Rect2((offset + center * factor - box * .5).floor(), box), false, tint)
	draw_set_transform(offset, 0, Vector2.ONE * factor)
